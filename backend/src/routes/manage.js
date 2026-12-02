// 운영진 기능: 모집 공고(re), 회비(dues), 장부(account_books)
// /api/clubs/:clubId/... 아래에 붙음 (목록표 28, 30, 31번)
// - 팀 화면용: /fees (회비 관리 ClubFeeManageScreen), /ledgers (장부 관리 ClubLedgerScreen)
// - 예전 방식: /dues, /account-books (그대로 동작)
const express = require('express');
const prisma = require('../lib/prisma');
const { ah, HttpError, toId, requireFields } = require('../lib/http');
const { formatDate, formatDateTime, formatIsoDate } = require('../lib/time');
const { requireAuth, assertMember, assertPresident } = require('../middleware/auth');
const { notify } = require('../lib/notify');
const { matchesKeyword } = require('../lib/koreanSearch');
const { scanReceipt } = require('../lib/gemini');
const { UPLOAD_DIR } = require('./uploads');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const router = express.Router({ mergeParams: true });

function parseDate(value, name) {
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) throw new HttpError(400, `${name} 날짜 형식이 올바르지 않습니다.`);
  return d;
}

// ───────── 모집 공고 (re) ─────────

const serializeRe = (r) => ({
  re_id: r.id,
  club_id: r.clubId,
  re_date: formatIsoDate(r.reDate),
  deadline_date: formatIsoDate(r.deadlineDate),
  status_code: r.statusCode,
  application_count: r._count?.applications ?? undefined,
});

// GET /api/clubs/:clubId/recruitments — 모집 공고 목록 (누구나)
router.get(
  '/recruitments',
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const list = await prisma.recruitment.findMany({
      where: { clubId },
      include: { _count: { select: { applications: true } } },
      orderBy: { reDate: 'desc' },
    });
    res.json(list.map(serializeRe));
  }),
);

// POST /api/clubs/:clubId/recruitments — 모집 공고 등록 (회장)  { reDate, deadlineDate? }
// 등록하면 이전 모집은 마감 처리되고, 동아리가 "모집중"으로 바뀜
router.post(
  '/recruitments',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const reDate = req.body.reDate ? parseDate(req.body.reDate, 'reDate') : new Date();
    const deadlineDate = req.body.deadlineDate ? parseDate(req.body.deadlineDate, 'deadlineDate') : null;
    if (deadlineDate && deadlineDate < reDate) throw new HttpError(400, '마감일은 모집 시작일 이후여야 합니다.');

    const [, created] = await prisma.$transaction([
      prisma.recruitment.updateMany({ where: { clubId, statusCode: 'OPEN' }, data: { statusCode: 'CLOSED' } }),
      prisma.recruitment.create({ data: { clubId, reDate, deadlineDate } }),
      prisma.club.update({ where: { id: clubId }, data: { isRecruiting: true, recruitDeadline: deadlineDate } }),
    ]);
    res.status(201).json(serializeRe(created));
  }),
);

// PATCH /api/clubs/:clubId/recruitments/:reId/close — 모집 마감 (회장)
router.patch(
  '/recruitments/:reId/close',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const reId = toId(req.params.reId, 'reId');
    await assertPresident(req.user.id, clubId);
    const r = await prisma.recruitment.findFirst({ where: { id: reId, clubId } });
    if (!r) throw new HttpError(404, '모집 공고를 찾을 수 없습니다.');
    const [updated] = await prisma.$transaction([
      prisma.recruitment.update({ where: { id: reId }, data: { statusCode: 'CLOSED' } }),
      prisma.club.update({ where: { id: clubId }, data: { isRecruiting: false } }),
    ]);
    res.json(serializeRe(updated));
  }),
);

// ───────── 날짜 도우미 (한국 시간 기준) ─────────

const KST_MS = 9 * 60 * 60 * 1000;

// 한국 시간 기준 연/월
function kstYearMonth(date = new Date()) {
  const d = new Date(new Date(date).getTime() + KST_MS);
  return { year: d.getUTCFullYear(), month: d.getUTCMonth() + 1 };
}

// 한국 시간으로 year년 month월 1일 0시 (= 그 달의 시작 순간)
function kstMonthStart(year, month) {
  return new Date(Date.UTC(year, month - 1, 1) - KST_MS);
}

// "2026-11-03" (한국 날짜)
function kstIsoDate(date) {
  const d = new Date(new Date(date).getTime() + KST_MS);
  return d.toISOString().slice(0, 10);
}

function parseYearMonth(query, { required = false } = {}) {
  const hasYear = query.year !== undefined && query.year !== '';
  const hasMonth = query.month !== undefined && query.month !== '';
  if (!hasYear && !hasMonth) {
    if (required) return kstYearMonth();
    return null;
  }
  const now = kstYearMonth();
  const year = hasYear ? Number(query.year) : now.year;
  const month = hasMonth ? Number(query.month) : null;
  if (!Number.isInteger(year) || year < 2000 || year > 2100) throw new HttpError(400, 'year 값이 올바르지 않습니다.');
  if (month !== null && (!Number.isInteger(month) || month < 1 || month > 12)) {
    throw new HttpError(400, 'month 값은 1~12 사이여야 합니다.');
  }
  if (required && month === null) throw new HttpError(400, 'month 값이 필요합니다.');
  return { year, month };
}

// 기간 조건 (month가 없으면 그 해 전체)
function kstRange(year, month) {
  if (month) {
    const end = month === 12 ? kstMonthStart(year + 1, 1) : kstMonthStart(year, month + 1);
    return { gte: kstMonthStart(year, month), lt: end };
  }
  return { gte: kstMonthStart(year, 1), lt: kstMonthStart(year + 1, 1) };
}

// ───────── 회비 관리 (/fees) — ClubFeeManageScreen ─────────
// dues 테이블 1줄 = 부원 1명의 한 달 회비 (is_paid 로 납부 여부)

const feeInclude = { user: { select: { name: true, stId: true } } };

// ClubFeeRecordModel 모양
const serializeFee = (d) => ({
  fee_id: d.id,
  club_id: d.clubId,
  user_id: d.userId,
  member_name: d.user?.name ?? '',
  student_id: d.user?.stId ?? '',
  year: d.feeYear,
  month: d.feeMonth,
  is_paid: d.isPaid,
  paid_at: d.paidAt ? d.paidAt.toISOString() : null,
  amount: d.amount,
});

// 이 동아리의 기본 회비 = 가장 최근에 낸 금액 (없으면 0)
async function defaultFeeAmount(clubId) {
  const last = await prisma.due.findFirst({
    where: { clubId, isPaid: true, amount: { gt: 0 } },
    orderBy: { id: 'desc' },
    select: { amount: true },
  });
  return last?.amount ?? 0;
}

// 그 달에 동아리 회원이었던 사람(그 달 말일까지 가입) 중 기록이 없는 사람은 "미납"으로 만들어 둠
async function ensureMonthRecords(clubId, year, month) {
  const monthEnd = month === 12 ? kstMonthStart(year + 1, 1) : kstMonthStart(year, month + 1);
  const members = await prisma.membership.findMany({
    where: { clubId, joinedAt: { lt: monthEnd } },
    select: { userId: true },
  });
  if (!members.length) return;
  const amount = await defaultFeeAmount(clubId);
  await prisma.due.createMany({
    data: members.map((m) => ({ clubId, userId: m.userId, feeYear: year, feeMonth: month, isPaid: false, paidAt: null, amount })),
    skipDuplicates: true, // 이미 있는 (동아리, 사람, 연, 월) 은 건너뜀
  });
}

// 지금 동아리 회원인 사람의 그 달 회비 목록
async function monthFeeRecords(clubId, year, month) {
  return prisma.due.findMany({
    where: { clubId, feeYear: year, feeMonth: month, user: { memberships: { some: { clubId } } } },
    include: feeInclude,
    orderBy: [{ user: { name: 'asc' } }, { id: 'asc' }],
  });
}

function parsePaid(body) {
  const v = body?.is_paid ?? body?.isPaid;
  if (typeof v !== 'boolean') throw new HttpError(400, 'is_paid 값(true/false)이 필요합니다.');
  return v;
}

// 납부/미납으로 바꿀 때의 데이터 (납부로 바꿨는데 금액이 0이면 기본 회비로 채움)
async function paidData(clubId, isPaid, current) {
  if (!isPaid) return { isPaid: false, paidAt: null };
  const data = { isPaid: true, paidAt: current?.isPaid && current.paidAt ? current.paidAt : new Date() };
  if (!current?.amount) {
    const amount = await defaultFeeAmount(clubId);
    if (amount) data.amount = amount;
  }
  return data;
}

// GET /api/clubs/:clubId/fees?year=2026&month=11 — 그 달 회비 납부 현황 (회장)
router.get(
  '/fees',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const { year, month } = parseYearMonth(req.query, { required: true });
    const now = kstYearMonth();
    // 아직 오지 않은 달은 빈 목록
    if (year * 12 + month > now.year * 12 + now.month) return res.json([]);
    await ensureMonthRecords(clubId, year, month);
    res.json((await monthFeeRecords(clubId, year, month)).map(serializeFee));
  }),
);

// PATCH /api/clubs/:clubId/fees/batch — 여러 명 한 번에 납부/미납 처리 (회장)  { fee_ids: [..], is_paid }
// (/fees/:feeId 보다 먼저 선언해야 "batch"가 feeId로 잡히지 않음)
router.patch(
  '/fees/batch',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const isPaid = parsePaid(req.body);
    const rawIds = req.body.fee_ids ?? req.body.feeIds;
    if (!Array.isArray(rawIds) || !rawIds.length) throw new HttpError(400, 'fee_ids 목록이 필요합니다.');
    const ids = [...new Set(rawIds.map((v) => toId(v, 'fee_ids')))];

    const records = await prisma.due.findMany({ where: { id: { in: ids }, clubId } });
    if (records.length !== ids.length) throw new HttpError(404, '이 동아리의 회비 기록이 아닌 항목이 있습니다.');

    // 바꿀 값을 먼저 다 계산한 뒤, 한 트랜잭션으로 저장
    const changes = [];
    for (const r of records) changes.push({ id: r.id, data: await paidData(clubId, isPaid, r) });
    await prisma.$transaction(changes.map((c) => prisma.due.update({ where: { id: c.id }, data: c.data })));
    const updated = await prisma.due.findMany({ where: { id: { in: ids } }, include: feeInclude, orderBy: { id: 'asc' } });
    res.json(updated.map(serializeFee));
  }),
);

// PATCH /api/clubs/:clubId/fees/:feeId — 한 명 납부/미납 처리 (회장)  { is_paid }
router.patch(
  '/fees/:feeId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const isPaid = parsePaid(req.body);
    const record = await prisma.due.findFirst({ where: { id: toId(req.params.feeId, 'feeId'), clubId } });
    if (!record) throw new HttpError(404, '해당 회비 납부 내역을 찾을 수 없습니다.');
    const updated = await prisma.due.update({
      where: { id: record.id },
      data: await paidData(clubId, isPaid, record),
      include: feeInclude,
    });
    res.json(serializeFee(updated));
  }),
);

// POST /api/clubs/:clubId/fees/remind — 미납 부원에게 알림 (회장)
// { year, month, target_user_ids?: [..] }  target_user_ids 를 안 보내면 그 달 미납자 전원
router.post(
  '/fees/remind',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const { year, month } = parseYearMonth(req.body || {}, { required: true });
    await ensureMonthRecords(clubId, year, month);

    let unpaid = (await monthFeeRecords(clubId, year, month)).filter((r) => !r.isPaid);
    const targets = req.body.target_user_ids ?? req.body.targetUserIds;
    if (Array.isArray(targets) && targets.length) {
      const wanted = new Set(targets.map(Number));
      unpaid = unpaid.filter((r) => wanted.has(r.userId));
    }
    unpaid = unpaid.filter((r) => r.userId !== req.user.id);

    const club = await prisma.club.findUnique({ where: { id: clubId }, select: { name: true } });
    await notify(
      unpaid.map((r) => r.userId),
      {
        type: '동아리 활동',
        title: `<${club.name}> ${month}월 회비 납부 안내`,
        content: `${year}년 ${month}월 회비가 아직 납부되지 않았어요. 총무 또는 회장에게 확인해 주세요.`,
      },
    );
    res.json({ sent_count: unpaid.length, target_user_ids: unpaid.map((r) => r.userId) });
  }),
);

// ───────── 회비 (dues) — 예전 방식 ─────────

// GET /api/clubs/:clubId/dues — 회비 납부 내역 (회원이면 볼 수 있음, 공개)
router.get(
  '/dues',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertMember(req.user.id, clubId);
    const list = await prisma.due.findMany({
      where: { clubId, isPaid: true },
      include: { user: { select: { stId: true, name: true } } },
      orderBy: [{ paidAt: 'desc' }, { id: 'desc' }],
    });
    res.json({
      total: list.reduce((sum, d) => sum + d.amount, 0),
      dues: list.map((d) => ({
        due_id: d.id,
        st_id: d.user.stId,
        name: d.user.name,
        amount: d.amount,
        year: d.feeYear,
        month: d.feeMonth,
        paid_at: d.paidAt ? formatDateTime(d.paidAt) : null,
      })),
    });
  }),
);

// POST /api/clubs/:clubId/dues — 납부 기록 (회장)  { stId, amount, paidAt?, year?, month? }
// 연/월을 안 보내면 납부일(한국 시간)의 연/월. 그 달 기록이 이미 있으면 납부로 바꿈
router.post(
  '/dues',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    requireFields(req.body, ['stId', 'amount']);
    const amount = Number(req.body.amount);
    if (!Number.isInteger(amount) || amount <= 0) throw new HttpError(400, '금액은 1원 이상의 정수여야 합니다.');
    const user = await prisma.user.findUnique({ where: { stId: String(req.body.stId) } });
    if (!user) throw new HttpError(404, '해당 학번의 회원이 없습니다.');
    await assertMember(user.id, clubId);

    const paidAt = req.body.paidAt ? parseDate(req.body.paidAt, 'paidAt') : new Date();
    const given = parseYearMonth(req.body); // 둘 다 없으면 null
    const year = given?.year ?? kstYearMonth(paidAt).year;
    const month = given?.month ?? kstYearMonth(paidAt).month;

    const d = await prisma.due.upsert({
      where: { clubId_userId_feeYear_feeMonth: { clubId, userId: user.id, feeYear: year, feeMonth: month } },
      create: { clubId, userId: user.id, feeYear: year, feeMonth: month, amount, isPaid: true, paidAt },
      update: { amount, isPaid: true, paidAt },
    });
    res.status(201).json({
      due_id: d.id,
      st_id: user.stId,
      name: user.name,
      amount: d.amount,
      year: d.feeYear,
      month: d.feeMonth,
      paid_at: formatDateTime(d.paidAt),
    });
  }),
);

// DELETE /api/clubs/:clubId/dues/:dueId — 잘못 적은 기록 삭제 (회장)
router.delete(
  '/dues/:dueId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const { count } = await prisma.due.deleteMany({ where: { id: toId(req.params.dueId, 'dueId'), clubId } });
    if (!count) throw new HttpError(404, '기록을 찾을 수 없습니다.');
    res.json({ ok: true });
  }),
);

// ───────── 장부 관리 (/ledgers) — ClubLedgerScreen, ClubLedgerWriteScreen ─────────

// ClubLedgerEntryModel 모양 (금액은 양수, 수입/지출은 type 으로 구분)
const serializeLedger = (a) => ({
  ledger_id: a.id,
  club_id: a.clubId,
  created_by_user_id: a.createdById ?? 0,
  type: a.amount >= 0 ? 'INCOME' : 'EXPENSE',
  transaction_date: kstIsoDate(a.createdAt),
  amount: Math.abs(a.amount),
  title: a.description ?? '',
  proof_img: a.proofImg,
  created_at: a.createdAt.toISOString(),
});

// 장부 목록 조회 (연/월 + 검색어: 내용 부분 일치, 초성 검색, 금액)
async function findLedgerEntries(clubId, query) {
  const where = { clubId };
  const ym = parseYearMonth(query);
  if (ym) where.createdAt = kstRange(ym.year, ym.month);
  let list = await prisma.accountBook.findMany({ where, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }] });
  const keyword = String(query.keyword ?? query.q ?? '').trim();
  if (keyword) {
    list = list.filter((a) => matchesKeyword(a.description ?? '', keyword) || String(Math.abs(a.amount)).includes(keyword));
  }
  return list;
}

function summarize(list) {
  const income = list.filter((a) => a.amount > 0).reduce((s, a) => s + a.amount, 0);
  const expense = list.filter((a) => a.amount < 0).reduce((s, a) => s - a.amount, 0);
  return { income, expense, balance: income - expense };
}

// GET /api/clubs/:clubId/ledgers?year=2026&month=11&keyword=간식 — 장부 내역 (회장)
router.get(
  '/ledgers',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    res.json((await findLedgerEntries(clubId, req.query)).map(serializeLedger));
  }),
);

// GET /api/clubs/:clubId/ledgers/summary?year=2026&month=11 — 수입/지출/잔액 합계 (회장)
router.get(
  '/ledgers/summary',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const period = summarize(await findLedgerEntries(clubId, req.query));
    const all = summarize(await prisma.accountBook.findMany({ where: { clubId }, select: { amount: true } }));
    res.json({ ...period, total_balance: all.balance });
  }),
);

// POST /api/clubs/:clubId/ledgers — 장부 작성 (회장)
// { type: "INCOME" | "EXPENSE", transaction_date: "2026-11-03", amount: 15000 (양수), title }
router.post(
  '/ledgers',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const type = String(req.body.type || '').toUpperCase();
    if (!['INCOME', 'EXPENSE'].includes(type)) throw new HttpError(400, 'type 은 INCOME 또는 EXPENSE 여야 합니다.');
    const amount = Number(req.body.amount);
    if (!Number.isInteger(amount) || amount <= 0) throw new HttpError(400, '금액은 1원 이상의 정수여야 합니다.');
    const title = String(req.body.title ?? '').trim();
    if (!title) throw new HttpError(400, '내용을 입력해 주세요.');

    let createdAt = new Date();
    const rawDate = req.body.transaction_date ?? req.body.transactionDate;
    if (rawDate) {
      const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(rawDate));
      if (!m) throw new HttpError(400, 'transaction_date 는 YYYY-MM-DD 형식이어야 합니다.');
      createdAt = new Date(`${m[1]}-${m[2]}-${m[3]}T12:00:00+09:00`); // 한국 날짜 정오로 저장
      if (Number.isNaN(createdAt.getTime())) throw new HttpError(400, 'transaction_date 날짜가 올바르지 않습니다.');
    }

    const a = await prisma.accountBook.create({
      data: {
        clubId,
        createdById: req.user.id,
        amount: type === 'INCOME' ? amount : -amount,
        description: title,
        proofImg: req.body.proof_img ? String(req.body.proof_img) : null,
        createdAt,
      },
    });
    res.status(201).json(serializeLedger(a));
  }),
);

// POST /api/clubs/:clubId/ledgers/receipt-scan — 영수증 사진을 Gemini로 읽기 (회장)
// { image_base64, mime_type?, file_name? }
// → { transaction_date, amount, store_name, items, title, proof_img }  (proof_img: 서버에 저장한 영수증 사진 주소)
router.post(
  '/ledgers/receipt-scan',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);

    const base64 = String(req.body.image_base64 || '').replace(/^data:[^,]+,/, '');
    if (!base64) throw new HttpError(400, '영수증 사진(image_base64)이 필요합니다.');
    const buffer = Buffer.from(base64, 'base64');
    if (buffer.length < 100) throw new HttpError(400, '사진 데이터가 올바르지 않습니다.');
    if (buffer.length > 7 * 1024 * 1024) throw new HttpError(413, '사진이 너무 커요. (최대 7MB)');

    const fileName = String(req.body.file_name || 'receipt.jpg');
    let mimeType = String(req.body.mime_type || '');
    if (!/^image\//.test(mimeType)) {
      const ext = path.extname(fileName).toLowerCase();
      mimeType = { '.png': 'image/png', '.webp': 'image/webp', '.heic': 'image/heic', '.gif': 'image/gif' }[ext] || 'image/jpeg';
    }

    const result = await scanReceipt({ base64: buffer.toString('base64'), mimeType });

    // 영수증 사진은 장부 증빙으로 쓰려고 서버에 저장
    const ext = { 'image/png': '.png', 'image/webp': '.webp', 'image/heic': '.heic', 'image/gif': '.gif' }[mimeType] || '.jpg';
    const saved = `${Date.now()}-${crypto.randomBytes(6).toString('hex')}-receipt${ext}`;
    await fs.promises.writeFile(path.join(UPLOAD_DIR, saved), buffer);

    res.json({ ...result, proof_img: `/uploads/${saved}` });
  }),
);

// DELETE /api/clubs/:clubId/ledgers/:ledgerId (회장)
router.delete(
  '/ledgers/:ledgerId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const { count } = await prisma.accountBook.deleteMany({ where: { id: toId(req.params.ledgerId, 'ledgerId'), clubId } });
    if (!count) throw new HttpError(404, '장부 내역을 찾을 수 없습니다.');
    res.json({ ok: true });
  }),
);

// ───────── 장부 (account_books) — 예전 방식 ─────────

// GET /api/clubs/:clubId/account-books?year=&month=&keyword= — 수입·지출 내역 + 잔액 (회원 공개)
router.get(
  '/account-books',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertMember(req.user.id, clubId);
    const list = await findLedgerEntries(clubId, req.query);
    res.json({
      ...summarize(list),
      entries: list.map((a) => ({
        entry_id: a.id,
        created_at: formatDate(a.createdAt),
        amount: a.amount,
        type: a.amount >= 0 ? '수입' : '지출',
        description: a.description,
        proof_img: a.proofImg,
      })),
    });
  }),
);

// POST /api/clubs/:clubId/account-books — 장부 기록 (회장)
// { amount (수입은 +, 지출은 -), description?, proofImg?, createdAt? }
router.post(
  '/account-books',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const amount = Number(req.body.amount);
    if (!Number.isInteger(amount) || amount === 0) throw new HttpError(400, '금액은 0이 아닌 정수여야 합니다. (지출은 음수)');
    const a = await prisma.accountBook.create({
      data: {
        clubId,
        createdById: req.user.id,
        amount,
        description: req.body.description ? String(req.body.description) : null,
        proofImg: req.body.proofImg ? String(req.body.proofImg) : null,
        createdAt: req.body.createdAt ? parseDate(req.body.createdAt, 'createdAt') : undefined,
      },
    });
    res.status(201).json({
      entry_id: a.id,
      created_at: formatDate(a.createdAt),
      amount: a.amount,
      type: a.amount >= 0 ? '수입' : '지출',
      description: a.description,
      proof_img: a.proofImg,
    });
  }),
);

// DELETE /api/clubs/:clubId/account-books/:entryId (회장)
router.delete(
  '/account-books/:entryId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const { count } = await prisma.accountBook.deleteMany({ where: { id: toId(req.params.entryId, 'entryId'), clubId } });
    if (!count) throw new HttpError(404, '기록을 찾을 수 없습니다.');
    res.json({ ok: true });
  }),
);

module.exports = router;
