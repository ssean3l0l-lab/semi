// 학교 이메일 인증코드 로그인 점검 스크립트
// 사용법: 서버를 켠 상태(npm run dev)에서  node scripts/smoke-email-login.js  [http://localhost:3000]
// - 실제 메일은 보내지 않고, 점검용 인증코드를 DB에 직접 넣어서 가입 → 로그인 흐름을 확인
// - 점검용으로 만든 계정과 인증 기록은 끝나면 지움
require('dotenv').config();
const crypto = require('crypto');
const prisma = require('../src/lib/prisma');

const BASE = (process.argv[2] || process.env.SMOKE_BASE || 'http://localhost:3000').replace(/\/$/, '');
const EMAIL = `smoketest${Date.now() % 100000}@g.shingu.ac.kr`;
const ST_ID = `99${String(Date.now()).slice(-6)}`;
let pass = 0;
let fail = 0;

function check(name, ok, detail = '') {
  if (ok) pass += 1;
  else fail += 1;
  console.log(`${ok ? '✅' : '❌'} ${name}${detail ? ` — ${detail}` : ''}`);
}

async function call(token, method, path, body) {
  const res = await fetch(`${BASE}/api${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: `Bearer ${token}` }) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let data = null;
  try {
    data = await res.json();
  } catch {
    // 본문 없음
  }
  return { status: res.status, data };
}

const hashCode = (email, code) =>
  crypto.createHash('sha256').update(`${email}:${code}:${process.env.JWT_SECRET}`).digest('hex');

// 서버가 보낸 것처럼 인증코드를 DB에 넣음
async function plantCode(email, code) {
  await prisma.emailVerification.updateMany({ where: { email, usedAt: null }, data: { usedAt: new Date() } });
  await prisma.emailVerification.create({ data: { email, codeHash: hashCode(email, code), expiresAt: new Date(Date.now() + 300000) } });
}

async function main() {
  console.log(`점검 대상: ${BASE}\n점검용 메일: ${EMAIL}\n`);

  let r = await call(null, 'POST', '/auth/login', { stId: '20241234', password: '1234' });
  check('예전 학번+비밀번호 로그인은 없어짐', r.status === 404);

  r = await call(null, 'POST', '/auth/email/send-code', { email: 'someone@gmail.com' });
  check('학교 메일이 아니면 거절', r.status === 400, r.data?.message);
  r = await call(null, 'POST', '/auth/email/send-code', { email: 'bad name@g.shingu.ac.kr' });
  check('형식이 이상한 메일은 거절', r.status === 400, r.data?.message);

  r = await call(null, 'POST', '/auth/email/send-code', { email: EMAIL.toUpperCase() });
  check('인증코드 발송 요청', r.status === 200 && r.data.email === EMAIL, r.data?.devMode ? '메일 설정 없음 → 서버 로그에 코드 출력' : 'Gmail로 발송');
  r = await call(null, 'POST', '/auth/email/send-code', { email: EMAIL });
  check('1분 안에 다시 요청하면 막힘', r.status === 429, r.data?.message);

  await plantCode(EMAIL, '123456');
  r = await call(null, 'POST', '/auth/email/verify', { email: EMAIL, code: '000000' });
  check('틀린 코드', r.status === 400 && /남음/.test(r.data?.message || ''), r.data?.message);
  r = await call(null, 'POST', '/auth/email/verify', { email: EMAIL, code: '123456' });
  check('맞는 코드 → 처음 온 사람은 가입 단계로', r.status === 200 && r.data.isNewUser === true && !!r.data.signupToken);
  const signupToken = r.data?.signupToken;
  r = await call(null, 'POST', '/auth/email/verify', { email: EMAIL, code: '123456' });
  check('같은 코드는 두 번 못 씀', r.status === 400);

  r = await call(null, 'POST', '/auth/email/signup', { signupToken, stId: ST_ID, name: '점검용', password: 'short' });
  check('비밀번호 규칙 검사(8자 이상, 영문+숫자)', r.status === 400, r.data?.message);
  r = await call(null, 'POST', '/auth/email/signup', { signupToken, stId: 'abc', name: '점검', password: 'test1234' });
  check('학번 형식 검사', r.status === 400, r.data?.message);
  r = await call(null, 'POST', '/auth/email/signup', { signupToken: 'bad', stId: ST_ID, name: '점검용', password: 'test1234' });
  check('가짜 가입 토큰은 거절', r.status === 401);
  r = await call(null, 'POST', '/auth/email/signup', { signupToken, stId: ST_ID, name: '점검용', department: '소프트웨어과', password: 'test1234' });
  check('가입 완료 + 로그인 토큰', r.status === 201 && !!r.data.token && r.data.user.email === EMAIL && r.data.user.st_id === ST_ID && r.data.user.hasPassword === true);
  const token = r.data?.token;

  r = await call(token, 'GET', '/auth/me');
  check('토큰으로 내 정보 확인', r.status === 200 && r.data.user.email === EMAIL && r.data.user.isPresident === false);

  r = await call(null, 'POST', '/auth/email/login', { email: EMAIL, password: 'test1234' });
  check('다음부터는 비밀번호로 바로 로그인 (인증코드 없음)', r.status === 200 && !!r.data.token);
  r = await call(null, 'POST', '/auth/email/login', { email: EMAIL, password: 'wrong999' });
  check('틀린 비밀번호는 거절', r.status === 401, r.data?.message);
  r = await call(null, 'POST', '/auth/email/login', { email: 'nobody123@g.shingu.ac.kr', password: 'test1234' });
  check('가입 안 한 메일은 안내', r.status === 404, r.data?.message);
  r = await call(token, 'PUT', '/auth/password', { password: 'newpass99' });
  check('비밀번호 변경', r.status === 200);
  r = await call(null, 'POST', '/auth/email/login', { email: EMAIL, password: 'newpass99' });
  check('새 비밀번호로 로그인', r.status === 200);

  await prisma.emailVerification.updateMany({ where: { email: EMAIL }, data: { createdAt: new Date(Date.now() - 120000) } });
  await plantCode(EMAIL, '654321');
  r = await call(null, 'POST', '/auth/email/verify', { email: EMAIL, code: '654321' });
  check('비밀번호 찾기: 인증코드로도 로그인 가능', r.status === 200 && r.data.isNewUser === false && !!r.data.token);

  await plantCode(EMAIL, '111111');
  for (let i = 0; i < 5; i += 1) await call(null, 'POST', '/auth/email/verify', { email: EMAIL, code: '222222' });
  r = await call(null, 'POST', '/auth/email/verify', { email: EMAIL, code: '111111' });
  check('5번 틀리면 맞는 코드도 막힘', r.status === 400, r.data?.message);

  console.log(`\n결과: ${pass}개 통과, ${fail}개 실패`);
  process.exitCode = fail ? 1 : 0;
}

main()
  .catch((e) => {
    console.error('\n점검 중 오류:', e.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.emailVerification.deleteMany({ where: { email: EMAIL } });
    await prisma.user.deleteMany({ where: { email: EMAIL } });
    await prisma.$disconnect();
  });
