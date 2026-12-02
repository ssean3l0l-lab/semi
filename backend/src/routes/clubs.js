// 동아리: 탐색, 상세, 내 동아리, 탈퇴, 게시판 목록 요약, 회원 관리
const express = require('express');
const prisma = require('../lib/prisma');
const { ah, HttpError, toId } = require('../lib/http');
const { asArray, cleanStringArray } = require('../lib/json');
const { requireAuth, optionalAuth, getMembership, assertClubExists, assertPresident } = require('../middleware/auth');
const s = require('../lib/serializers');
const { notify } = require('../lib/notify');
const { toRoleCode, roleLabel, roleOrder } = require('../lib/roles');

const router = express.Router();

const withCount = { _count: { select: { memberships: true } } };

// GET /api/clubs?category=학술&q=헬로  — 탐색 화면 (ExploreScreen)
router.get(
  '/',
  ah(async (req, res) => {
    const { category, q } = req.query;
    const where = {};
    if (category && category !== '전체') where.category = String(category);
    if (q && String(q).trim()) {
      const keyword = String(q).trim();
      where.OR = [{ name: { contains: keyword } }, { description: { contains: keyword } }];
    }
    const clubs = await prisma.club.findMany({
      where,
      include: { ...withCount, faqs: true },
      orderBy: { id: 'asc' },
    });
    res.json(clubs.map((c) => s.club(c)));
  }),
);

// GET /api/clubs/me/joined — 내 동아리 (MyClubsScreen.joinedClubs 대체)
router.get(
  '/me/joined',
  requireAuth,
  ah(async (req, res) => {
    const memberships = await prisma.membership.findMany({
      where: { userId: req.user.id },
      include: { club: { include: withCount } },
      orderBy: { joinedAt: 'asc' },
    });
    res.json(memberships.map(s.myClub));
  }),
);

// GET /api/clubs/boards/summaries?scope=mine|all — 게시판 탭 (BoardScreen)
router.get(
  '/boards/summaries',
  optionalAuth,
  ah(async (req, res) => {
    const scope = req.query.scope === 'mine' ? 'mine' : 'all';
    const where = {};
    if (scope === 'mine') {
      if (!req.user) throw new HttpError(401, '로그인이 필요합니다.');
      where.memberships = { some: { userId: req.user.id } };
    }
    const clubs = await prisma.club.findMany({
      where,
      include: {
        ...withCount,
        posts: { orderBy: { createdAt: 'desc' }, take: 2 },
      },
      orderBy: { id: 'asc' },
    });

    // 최근 3일 안에 올라온 글 수 = "새 글" 배지
    const since = new Date(Date.now() - 3 * 24 * 60 * 60 * 1000);
    const counts = await prisma.post.groupBy({
      by: ['clubId'],
      where: { clubId: { in: clubs.map((c) => c.id) }, createdAt: { gte: since } },
      _count: { _all: true },
    });
    const countMap = new Map(counts.map((c) => [c.clubId, c._count._all]));

    res.json(clubs.map((c) => s.boardSummary(c, countMap.get(c.id) ?? 0)));
  }),
);

// GET /api/clubs/:clubId — 동아리 상세 (ClubDetailScreen)
router.get(
  '/:clubId',
  optionalAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const exists = await prisma.club.findUnique({ where: { id: clubId }, select: { id: true } });
    if (!exists) throw new HttpError(404, '동아리를 찾을 수 없습니다.');
    // 상세를 볼 때마다 조회수 +1
    const club = await prisma.club.update({
      where: { id: clubId },
      data: { viewCount: { increment: 1 } },
      include: { ...withCount, faqs: { orderBy: { id: 'asc' } } },
    });

    const recentNews = await prisma.newsPost.findMany({
      where: { clubId },
      orderBy: { createdAt: 'desc' },
      take: 9,
      select: { images: true },
    });
    const newsImages = recentNews.flatMap((n) => asArray(n.images)).slice(0, 9);

    let isJoined = false;
    let myRole = null;
    let hasApplied = false;
    if (req.user) {
      const m = await getMembership(req.user.id, clubId);
      isJoined = !!m;
      myRole = m?.role ?? null;
      hasApplied =
        (await prisma.application.count({
          where: { userId: req.user.id, clubId, status: { in: ['SUBMITTED', 'INTERVIEW'] } },
        })) > 0;
    }

    res.json(s.club(club, { newsImages, isJoined, myRole, hasApplied }));
  }),
);

// PATCH /api/clubs/:clubId — 동아리 정보 수정 (회장)
// { description, logoUrl, bannerUrl, meetingTime, location, isRecruiting, recruitDeadline, hasInterview, activities[] }
router.patch(
  '/:clubId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);

    const data = {};
    for (const key of ['name', 'description', 'logoUrl', 'bannerUrl', 'meetingTime', 'location']) {
      if (req.body[key] !== undefined) data[key] = String(req.body[key]);
    }
    for (const key of ['isRecruiting', 'hasInterview']) {
      if (req.body[key] !== undefined) data[key] = !!req.body[key];
    }
    if (req.body.recruitDeadline !== undefined) {
      if (req.body.recruitDeadline === null) data.recruitDeadline = null;
      else {
        const d = new Date(req.body.recruitDeadline);
        if (Number.isNaN(d.getTime())) throw new HttpError(400, 'recruitDeadline 날짜 형식이 올바르지 않습니다.');
        data.recruitDeadline = d;
      }
    }
    if (req.body.activities !== undefined) data.activities = cleanStringArray(req.body.activities);

    // 모집 여부를 바꾸면 모집 공고(re) 테이블도 같이 맞춤
    if (data.isRecruiting !== undefined) {
      const open = await prisma.recruitment.findFirst({ where: { clubId, statusCode: 'OPEN' } });
      if (data.isRecruiting && !open) {
        await prisma.recruitment.create({
          data: { clubId, reDate: new Date(), deadlineDate: data.recruitDeadline ?? null },
        });
      } else if (!data.isRecruiting && open) {
        await prisma.recruitment.updateMany({ where: { clubId, statusCode: 'OPEN' }, data: { statusCode: 'CLOSED' } });
      } else if (open && data.recruitDeadline !== undefined) {
        await prisma.recruitment.update({ where: { id: open.id }, data: { deadlineDate: data.recruitDeadline } });
      }
    }

    const club = await prisma.club.update({
      where: { id: clubId },
      data,
      include: { ...withCount, faqs: true },
    });
    res.json(s.club(club));
  }),
);

// PUT /api/clubs/:clubId/faqs — 동아리 FAQ 전체 교체 (회장)  { faqs: [{ question, answer }] }
router.put(
  '/:clubId/faqs',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const faqs = asArray(req.body.faqs)
      .filter((f) => f && String(f.question || '').trim() && String(f.answer || '').trim())
      .map((f) => ({ clubId, question: String(f.question).trim(), answer: String(f.answer).trim() }));

    await prisma.$transaction([
      prisma.clubFaq.deleteMany({ where: { clubId } }),
      prisma.clubFaq.createMany({ data: faqs }),
    ]);
    const saved = await prisma.clubFaq.findMany({ where: { clubId }, orderBy: { id: 'asc' } });
    res.json(saved.map((f) => ({ faq_id: f.id, question: f.question, answer: f.answer })));
  }),
);

// DELETE /api/clubs/:clubId/membership — 동아리 탈퇴  { reason }
router.delete(
  '/:clubId/membership',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertClubExists(clubId);
    const m = await getMembership(req.user.id, clubId);
    if (!m) throw new HttpError(404, '가입된 동아리가 아닙니다.');
    if (m.role === 'PRESIDENT') {
      const presidents = await prisma.membership.count({ where: { clubId, role: 'PRESIDENT' } });
      if (presidents <= 1) throw new HttpError(400, '회장은 다른 회원에게 회장을 넘긴 뒤 탈퇴할 수 있습니다.');
    }
    const reason = String(req.body?.reason || '').trim() || '사유 없음';

    await prisma.$transaction([
      prisma.membership.delete({ where: { id: m.id } }),
      prisma.withdrawal.create({ data: { userId: req.user.id, clubId, reason } }),
    ]);
    res.json({ ok: true });
  }),
);

// ───────── 부원 관리 (ClubMemberManageScreen) ─────────

// 학번 앞 4자리(입학 연도)로 학년 계산 — 3월에 새 학년 시작, 1~4학년
function gradeFromStudentId(stId) {
  const entry = Number(String(stId).slice(0, 4));
  if (!Number.isInteger(entry) || entry < 2000) return '';
  const now = new Date();
  const schoolYear = now.getMonth() + 1 >= 3 ? now.getFullYear() : now.getFullYear() - 1;
  const grade = Math.min(Math.max(schoolYear - entry + 1, 1), 4);
  return `${grade}학년`;
}

// ClubMemberModel 모양 (snake_case + 예전 camelCase 키도 같이)
function serializeMember(m, me) {
  return {
    member_id: m.id,
    club_id: m.clubId,
    user_id: m.userId,
    name: m.user.name,
    student_id: m.user.stId,
    department: m.user.department ?? '',
    grade: gradeFromStudentId(m.user.stId),
    role: roleLabel(m.role), // 회장 | 부회장 | 총무 | 기획부장 | 홍보 부장 | 관리 부장 | 부원
    role_code: m.role,
    is_current_user: m.userId === me,
    joined_at: m.joinedAt,
    // 예전 응답 키
    userId: m.userId,
    stId: m.user.stId,
    joinedAt: m.joinedAt,
  };
}

async function findMember(clubId, memberId) {
  const m = await prisma.membership.findFirst({ where: { id: memberId, clubId }, include: { user: true } });
  if (!m) throw new HttpError(404, '해당 부원을 찾을 수 없습니다.');
  return m;
}

// GET /api/clubs/:clubId/members?role=총무&q=김 — 부원 목록 (회장)  직책 순 → 가입 순
router.get(
  '/:clubId/members',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const where = { clubId };
    if (req.query.role && req.query.role !== '전체') {
      const code = toRoleCode(req.query.role);
      if (!code) throw new HttpError(400, '알 수 없는 직책입니다.');
      where.role = code;
    }
    const q = String(req.query.q || '').trim();
    if (q) where.user = { OR: [{ name: { contains: q } }, { stId: { contains: q } }] };

    const members = await prisma.membership.findMany({ where, include: { user: true }, orderBy: { joinedAt: 'asc' } });
    members.sort((a, b) => roleOrder(a.role) - roleOrder(b.role));
    res.json(members.map((m) => serializeMember(m, req.user.id)));
  }),
);

// 직책 변경 공통 처리 — 회장으로 바꾸기는 "회장 권한 위임"으로만 가능
async function changeRole(req, clubId, target) {
  const code = toRoleCode(req.body.role);
  if (!code) throw new HttpError(400, '알 수 없는 직책입니다. (회장, 부회장, 총무, 기획부장, 홍보 부장, 관리 부장, 부원)');
  if (code === 'PRESIDENT' && target.role !== 'PRESIDENT') {
    throw new HttpError(400, '회장은 "회장 권한 위임"으로만 바꿀 수 있습니다.');
  }
  if (target.role === 'PRESIDENT' && code !== 'PRESIDENT') {
    throw new HttpError(400, '다른 부원에게 먼저 회장 권한을 위임해야 직책을 변경할 수 있습니다.');
  }
  const updated = await prisma.membership.update({ where: { id: target.id }, data: { role: code }, include: { user: true } });
  if (updated.role !== target.role && updated.userId !== req.user.id) {
    const club = await prisma.club.findUnique({ where: { id: clubId }, select: { name: true } });
    await notify(updated.userId, {
      type: '동아리 활동',
      title: `<${club.name}> 직책이 변경되었어요`,
      content: `새 직책: ${roleLabel(updated.role)}`,
    });
  }
  return serializeMember(updated, req.user.id);
}

// PATCH /api/clubs/:clubId/members/:memberId/role — 직책 변경 (회장)  { role: "총무" }
router.patch(
  '/:clubId/members/:memberId/role',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertPresident(req.user.id, clubId);
    const target = await findMember(clubId, toId(req.params.memberId, 'memberId'));
    res.json(await changeRole(req, clubId, target));
  }),
);

// POST /api/clubs/:clubId/members/:memberId/transfer-president — 회장 권한 위임 (회장)
// 한 번의 DB 트랜잭션으로 지금 회장은 '부원', 대상 부원은 '회장'이 됨
router.post(
  '/:clubId/members/:memberId/transfer-president',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const me = await assertPresident(req.user.id, clubId);
    const target = await findMember(clubId, toId(req.params.memberId, 'memberId'));
    if (target.id === me.id) throw new HttpError(400, '이미 회장 권한을 보유하고 있습니다.');

    await prisma.$transaction([
      prisma.membership.update({ where: { id: me.id }, data: { role: 'MEMBER' } }),
      prisma.membership.update({ where: { id: target.id }, data: { role: 'PRESIDENT' } }),
    ]);

    const club = await prisma.club.findUnique({ where: { id: clubId }, select: { name: true } });
    await notify(target.userId, {
      type: '동아리 활동',
      title: `<${club.name}> 회장 권한을 넘겨받았어요`,
      content: '이제 동아리 관리 메뉴를 사용할 수 있어요.',
    });

    const members = await prisma.membership.findMany({ where: { clubId }, include: { user: true }, orderBy: { joinedAt: 'asc' } });
    members.sort((a, b) => roleOrder(a.role) - roleOrder(b.role));
    res.json({ ok: true, members: members.map((m) => serializeMember(m, req.user.id)) });
  }),
);

// DELETE /api/clubs/:clubId/members/:memberId — 부원 강퇴 (회장)  { reason? }
router.delete(
  '/:clubId/members/:memberId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    // 서버(시드니) ↔ DB(서울) 왕복이 길어서, 서로 상관없는 조회는 한 번에 동시에
    const [, target, club] = await Promise.all([
      assertPresident(req.user.id, clubId),
      findMember(clubId, toId(req.params.memberId, 'memberId')),
      prisma.club.findUnique({ where: { id: clubId }, select: { name: true } }),
    ]);
    if (target.role === 'PRESIDENT') throw new HttpError(400, '회장 본인은 강퇴할 수 없습니다.');

    const reason = String(req.body?.reason || '').trim();
    await prisma.$transaction([
      prisma.membership.delete({ where: { id: target.id } }),
      prisma.withdrawal.create({ data: { userId: target.userId, clubId, reason: `강퇴${reason ? `: ${reason}` : ''}` } }),
    ]);
    res.json({ ok: true, member_id: target.id });

    // 알림은 응답을 보낸 뒤에 (회장이 기다리지 않게)
    notify(target.userId, {
      type: '동아리 활동',
      title: `<${club?.name ?? '동아리'}> 동아리에서 제외되었어요`,
      content: '궁금한 점은 동아리 회장에게 문의해 주세요.',
    }).catch((e) => console.error('강퇴 알림 실패', e));
  }),
);

// PATCH /api/clubs/:clubId/members/:userId — (예전 방식) user id로 직책 변경 (회장)  { role }
router.patch(
  '/:clubId/members/:userId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const userId = toId(req.params.userId, 'userId');
    await assertPresident(req.user.id, clubId);
    const target = await prisma.membership.findUnique({
      where: { userId_clubId: { userId, clubId } },
      include: { user: true },
    });
    if (!target) throw new HttpError(404, '해당 회원이 없습니다.');
    res.json(await changeRole(req, clubId, target));
  }),
);

module.exports = router;
