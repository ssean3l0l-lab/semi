// 로그인 / 회원가입 — 학교 구글 메일(아이디@g.shingu.ac.kr)만 사용
//
// [처음 가입] 이메일 인증은 처음 한 번만
// 1) POST /api/auth/email/send-code  { email }          → 학교 메일로 인증코드 발송 (5분 유효)
// 2) POST /api/auth/email/verify     { email, code }    → 처음인 사람: 가입용 토큰(signupToken, 15분)
// 3) POST /api/auth/email/signup     { signupToken, stId, name, department, password } → 가입 완료 + 로그인 토큰
//
// [다음부터] POST /api/auth/email/login { email, password } → 로그인 토큰 (인증코드 없이)
//
// [비밀번호를 잊었을 때 / 비밀번호 없이 가입한 예전 계정]
// send-code → verify(가입한 사람이면 바로 로그인 토큰) → PUT /api/auth/password { password } 로 새 비밀번호 설정
const crypto = require('crypto');
const express = require('express');
const jwt = require('jsonwebtoken');
const prisma = require('../lib/prisma');
const { ah, HttpError, requireFields } = require('../lib/http');
const { sendMail } = require('../lib/mailer');
const { hashPassword, verifyPassword } = require('../lib/password');
const { signToken, requireAuth } = require('../middleware/auth');
const s = require('../lib/serializers');

const router = express.Router();

// 로그인 응답의 user — 팀 화면 ShinguUserAccount.fromJson 키(userId, email, name, nickname, isPresident)도 같이
async function userPayload(u) {
  const presidentCount = await prisma.membership.count({ where: { userId: u.id, role: 'PRESIDENT' } });
  return {
    ...s.user(u),
    userId: u.id,
    nickname: u.name,
    profileImageUrl: u.profileImg,
    isPresident: presidentCount > 0,
    hasPassword: !!u.passwordHash, // false면 앱에서 비밀번호 설정 화면을 띄움
  };
}

const DOMAIN = 'g.shingu.ac.kr';
const EMAIL_RE = /^[a-z0-9][a-z0-9._%+-]{0,63}@g\.shingu\.ac\.kr$/;
const CODE_TTL_MS = 5 * 60 * 1000; // 인증코드 유효 시간 5분
const RESEND_WAIT_MS = 60 * 1000; // 같은 메일로 다시 보내려면 1분 기다리기
const MAX_PER_HOUR = 5; // 한 메일에 1시간 최대 5번 발송
const MAX_ATTEMPTS = 5; // 코드 하나당 최대 5번까지 틀릴 수 있음
const MAX_PER_IP_HOUR = 30; // 한 IP에서 1시간 최대 30번 발송

function normalizeEmail(value) {
  const email = String(value ?? '').trim().toLowerCase();
  if (!email) throw new HttpError(400, '학교 이메일을 입력해 주세요.');
  if (!email.endsWith(`@${DOMAIN}`)) throw new HttpError(400, `신구대학교 이메일(@${DOMAIN})만 사용할 수 있어요.`);
  if (!EMAIL_RE.test(email)) throw new HttpError(400, '이메일 형식이 올바르지 않아요.');
  return email;
}

const hashCode = (email, code) =>
  crypto.createHash('sha256').update(`${email}:${code}:${process.env.JWT_SECRET}`).digest('hex');

// 비밀번호 규칙: 8~64자, 영문과 숫자 모두 포함
function checkPassword(value) {
  const pw = String(value ?? '');
  if (pw.length < 8 || pw.length > 64) throw new HttpError(400, '비밀번호는 8~64자로 입력해 주세요.');
  if (!/[A-Za-z]/.test(pw) || !/\d/.test(pw)) throw new HttpError(400, '비밀번호에 영문과 숫자를 모두 넣어 주세요.');
  return pw;
}

// 비밀번호 틀린 횟수 (메일별, 15분 동안 10번 틀리면 잠시 막음)
const loginFails = new Map();
function checkLoginLimit(email) {
  const now = Date.now();
  const fails = (loginFails.get(email) || []).filter((t) => now - t < 15 * 60 * 1000);
  loginFails.set(email, fails);
  if (fails.length >= 10) throw new HttpError(429, '비밀번호를 너무 많이 틀렸어요. 15분 후에 다시 시도하거나 "비밀번호 찾기"를 이용해 주세요.');
  return fails;
}

// IP별 발송 횟수 (서버 메모리에 1시간 동안만 기억)
const ipHits = new Map();
function checkIpLimit(ip) {
  const now = Date.now();
  const hits = (ipHits.get(ip) || []).filter((t) => now - t < 60 * 60 * 1000);
  if (hits.length >= MAX_PER_IP_HOUR) throw new HttpError(429, '요청이 너무 많아요. 잠시 후 다시 시도해 주세요.');
  hits.push(now);
  ipHits.set(ip, hits);
}

// POST /api/auth/email/send-code  { email }
router.post(
  '/email/send-code',
  ah(async (req, res) => {
    const email = normalizeEmail(req.body?.email);

    const recent = await prisma.emailVerification.findMany({
      where: { email, createdAt: { gte: new Date(Date.now() - 60 * 60 * 1000) } },
      orderBy: { createdAt: 'desc' },
    });
    if (recent[0] && Date.now() - recent[0].createdAt.getTime() < RESEND_WAIT_MS) {
      const wait = Math.ceil((RESEND_WAIT_MS - (Date.now() - recent[0].createdAt.getTime())) / 1000);
      throw new HttpError(429, `인증코드는 ${wait}초 후에 다시 받을 수 있어요.`);
    }
    if (recent.length >= MAX_PER_HOUR) throw new HttpError(429, '인증코드를 너무 많이 요청했어요. 1시간 후에 다시 시도해 주세요.');
    checkIpLimit(req.ip);

    const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
    // 이전에 보낸 코드는 쓸 수 없게 하고 새 코드 저장
    await prisma.$transaction([
      prisma.emailVerification.updateMany({ where: { email, usedAt: null }, data: { usedAt: new Date() } }),
      prisma.emailVerification.create({
        data: { email, codeHash: hashCode(email, code), expiresAt: new Date(Date.now() + CODE_TTL_MS) },
      }),
    ]);

    let result;
    try {
      result = await sendMail({
        to: email,
        subject: `[신구대 동아리] 인증코드 ${code}`,
        text: `신구대 동아리 앱 인증코드는 ${code} 입니다.\n5분 안에 앱에 입력해 주세요.\n본인이 요청하지 않았다면 이 메일은 무시하셔도 됩니다.`,
        html: `<div style="font-family:sans-serif;max-width:420px;margin:auto;padding:24px">
          <h2 style="color:#8CC63F;margin:0 0 16px">신구대 동아리 앱</h2>
          <p>아래 인증코드를 앱에 입력해 주세요. (5분 동안 유효)</p>
          <p style="font-size:32px;font-weight:bold;letter-spacing:8px;margin:24px 0">${code}</p>
          <p style="color:#888;font-size:13px">본인이 요청하지 않았다면 이 메일은 무시하셔도 됩니다.</p></div>`,
      });
    } catch (e) {
      console.error('인증 메일 발송 실패:', e.message);
      await prisma.emailVerification.updateMany({ where: { email, usedAt: null }, data: { usedAt: new Date() } });
      throw new HttpError(502, '인증 메일을 보내지 못했어요. 잠시 후 다시 시도해 주세요.');
    }

    res.json({ ok: true, email, expiresInSec: CODE_TTL_MS / 1000, devMode: !result.delivered });
  }),
);

// POST /api/auth/email/verify  { email, code }
router.post(
  '/email/verify',
  ah(async (req, res) => {
    const email = normalizeEmail(req.body?.email);
    const code = String(req.body?.code ?? '').trim();
    if (!/^\d{6}$/.test(code)) throw new HttpError(400, '인증코드 6자리를 입력해 주세요.');

    const v = await prisma.emailVerification.findFirst({
      where: { email, usedAt: null },
      orderBy: { createdAt: 'desc' },
    });
    if (!v || v.expiresAt < new Date()) throw new HttpError(400, '인증코드가 만료되었어요. 다시 받아 주세요.');
    if (v.attempts >= MAX_ATTEMPTS) throw new HttpError(400, '인증코드를 너무 많이 틀렸어요. 새 코드를 받아 주세요.');

    const ok = crypto.timingSafeEqual(Buffer.from(v.codeHash), Buffer.from(hashCode(email, code)));
    if (!ok) {
      const updated = await prisma.emailVerification.update({ where: { id: v.id }, data: { attempts: { increment: 1 } } });
      const left = MAX_ATTEMPTS - updated.attempts;
      throw new HttpError(400, left > 0 ? `인증코드가 맞지 않아요. (${left}번 남음)` : '인증코드를 너무 많이 틀렸어요. 새 코드를 받아 주세요.');
    }
    await prisma.emailVerification.update({ where: { id: v.id }, data: { usedAt: new Date() } });

    const user = await prisma.user.findUnique({ where: { email } });
    if (user) return res.json({ isNewUser: false, token: signToken(user), user: await userPayload(user) });

    // 처음 온 사람 → 가입 정보 입력 화면으로 (15분 안에 가입 완료)
    const signupToken = jwt.sign({ purpose: 'signup', email }, process.env.JWT_SECRET, { expiresIn: '15m' });
    res.json({ isNewUser: true, email, signupToken });
  }),
);

// POST /api/auth/email/signup  { signupToken, stId, name, department }
router.post(
  '/email/signup',
  ah(async (req, res) => {
    requireFields(req.body, ['signupToken', 'stId', 'name', 'password']);
    const password = checkPassword(req.body.password);
    let payload;
    try {
      payload = jwt.verify(String(req.body.signupToken), process.env.JWT_SECRET);
    } catch {
      throw new HttpError(401, '인증 시간이 지났어요. 이메일 인증을 다시 해 주세요.');
    }
    if (payload.purpose !== 'signup' || !payload.email) throw new HttpError(401, '잘못된 가입 요청입니다.');
    const email = normalizeEmail(payload.email);

    const stId = String(req.body.stId).trim();
    const name = String(req.body.name).trim();
    const department = req.body.department ? String(req.body.department).trim() : null;
    if (!/^\d{6,10}$/.test(stId)) throw new HttpError(400, '학번은 숫자 6~10자리로 입력해 주세요.');
    if (name.length < 2 || name.length > 20) throw new HttpError(400, '이름은 2~20자로 입력해 주세요.');
    if (department && department.length > 40) throw new HttpError(400, '학과 이름이 너무 길어요.');

    if (await prisma.user.findUnique({ where: { email } })) throw new HttpError(409, '이미 가입된 이메일이에요. 로그인해 주세요.');

    const sameStId = await prisma.user.findUnique({ where: { stId } });
    let user;
    if (sameStId && sameStId.email) {
      throw new HttpError(409, '이미 다른 이메일로 가입된 학번이에요.');
    } else if (sameStId) {
      // 이메일 로그인 도입 전에 만들어진 계정(메일 없음) → 이 학교 메일과 연결
      user = await prisma.user.update({
        where: { id: sameStId.id },
        data: { email, name, department, passwordHash: hashPassword(password) },
      });
    } else {
      user = await prisma.user.create({
        data: { stId, email, name, department, passwordHash: hashPassword(password), notificationSetting: { create: {} } },
      });
    }
    res.status(201).json({ token: signToken(user), user: await userPayload(user) });
  }),
);

// POST /api/auth/email/login  { email, password } — 가입한 사람은 인증코드 없이 로그인
router.post(
  '/email/login',
  ah(async (req, res) => {
    const email = normalizeEmail(req.body?.email);
    const password = String(req.body?.password ?? '');
    if (!password) throw new HttpError(400, '비밀번호를 입력해 주세요.');
    const fails = checkLoginLimit(email);

    const user = await prisma.user.findUnique({ where: { email } });
    if (!user) throw new HttpError(404, '가입하지 않은 이메일이에요. "처음이에요"를 눌러 학교 메일 인증부터 해 주세요.');
    if (!user.passwordHash) {
      throw new HttpError(409, '아직 비밀번호가 없는 계정이에요. "비밀번호 찾기"로 메일 인증 후 비밀번호를 만들어 주세요.');
    }
    if (!verifyPassword(password, user.passwordHash)) {
      fails.push(Date.now());
      throw new HttpError(401, '이메일 또는 비밀번호가 맞지 않아요.');
    }
    loginFails.delete(email);
    res.json({ token: signToken(user), user: await userPayload(user) });
  }),
);

// PUT /api/auth/password  { password } — 비밀번호 설정/변경 (로그인한 상태에서)
router.put(
  '/password',
  requireAuth,
  ah(async (req, res) => {
    const password = checkPassword(req.body?.password);
    const user = await prisma.user.update({ where: { id: req.user.id }, data: { passwordHash: hashPassword(password) } });
    res.json({ ok: true, user: await userPayload(user) });
  }),
);

// GET /api/auth/me  — 토큰이 아직 유효한지 확인 (앱 시작 시 자동 로그인용)
router.get(
  '/me',
  requireAuth,
  ah(async (req, res) => {
    const user = await prisma.user.findUnique({ where: { id: req.user.id } });
    if (!user) throw new HttpError(401, '존재하지 않는 사용자입니다.');
    res.json({ user: await userPayload(user) });
  }),
);

module.exports = router;
