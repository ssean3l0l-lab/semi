// 팀 화면용 새 API 점검 스크립트
// 사용법: 서버를 켠 상태(npm run dev)에서  node scripts/smoke-team-features.js  [http://localhost:3000]
// - 김신구(학번 20241234, HelloWorld 회장) 계정의 토큰을 만들어서 새 API를 차례로 호출
// - 테스트로 바꾼 데이터(직책, 회장 위임, 강퇴, 회비, 장부, 댓글, 즐겨찾기)는 끝나면 원래대로 돌려놓음
require('dotenv').config();
const prisma = require('../src/lib/prisma');
const { signToken } = require('../src/middleware/auth');

const BASE = (process.argv[2] || process.env.SMOKE_BASE || 'http://localhost:3000').replace(/\/$/, '');
const CLUB = 1;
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

// 이메일 인증 없이 점검용 토큰을 바로 만듦 (서버와 같은 JWT_SECRET 사용)
async function login(stId) {
  const user = await prisma.user.findUnique({ where: { stId } });
  if (!user) throw new Error(`${stId} 사용자가 없어요. (npm run db:seed 데이터 필요)`);
  return signToken(user);
}

async function main() {
  console.log(`점검 대상: ${BASE}\n`);
  const started = new Date(Date.now() - 5_000);
  const t = await login('20241234');

  // ───── 부원 관리 ─────
  console.log('[부원 관리]');
  let r = await call(t, 'GET', `/clubs/${CLUB}/members`);
  check('부원 목록', r.status === 200 && Array.isArray(r.data) && r.data.length > 0, `${r.data?.length}명`);
  const members = r.data;
  const me = members.find((m) => m.is_current_user);
  check('회장이 맨 위 + 한글 직책', members[0]?.role === '회장' && me?.role === '회장', `${members[0]?.name} ${members[0]?.role}`);
  check('학년 계산', /학년$/.test(members[0]?.grade || ''), members[0]?.grade);

  r = await call(t, 'GET', `/clubs/${CLUB}/members?role=${encodeURIComponent('총무')}`);
  check('직책 필터(총무)', r.status === 200 && r.data.every((m) => m.role === '총무'), `${r.data?.length}명`);

  const plain = members.find((m) => m.role === '부원');
  r = await call(t, 'PATCH', `/clubs/${CLUB}/members/${plain.member_id}/role`, { role: '홍보 부장' });
  check('직책 변경 → 홍보 부장', r.status === 200 && r.data.role === '홍보 부장', plain.name);
  r = await call(t, 'PATCH', `/clubs/${CLUB}/members/${plain.member_id}/role`, { role: '부원' });
  check('직책 되돌리기 → 부원', r.status === 200 && r.data.role === '부원');
  r = await call(t, 'PATCH', `/clubs/${CLUB}/members/${plain.member_id}/role`, { role: '회장' });
  check('직책 변경으로 회장 지정은 막힘', r.status === 400, r.data?.message);
  r = await call(t, 'PATCH', `/clubs/${CLUB}/members/${me.member_id}/role`, { role: '부원' });
  check('회장 본인 직책 변경은 막힘', r.status === 400, r.data?.message);
  r = await call(t, 'DELETE', `/clubs/${CLUB}/members/${me.member_id}`);
  check('회장 강퇴는 막힘', r.status === 400, r.data?.message);
  r = await call(t, 'POST', `/clubs/${CLUB}/members/${me.member_id}/transfer-president`);
  check('자기 자신에게 위임은 막힘', r.status === 400, r.data?.message);

  // 회장 위임 → 다시 돌려받기
  const vice = members.find((m) => m.role === '부회장') || plain;
  const viceRoleCode = vice.role_code;
  r = await call(t, 'POST', `/clubs/${CLUB}/members/${vice.member_id}/transfer-president`);
  const after = r.data?.members || [];
  check(
    '회장 위임',
    r.status === 200 && after.find((m) => m.member_id === vice.member_id)?.role === '회장' && after.find((m) => m.member_id === me.member_id)?.role === '부원',
    `${vice.name}에게`,
  );
  r = await call(t, 'GET', `/clubs/${CLUB}/members`);
  check('위임 후 예전 회장은 관리 불가(403)', r.status === 403);
  const tv = await login(vice.student_id);
  r = await call(tv, 'POST', `/clubs/${CLUB}/members/${me.member_id}/transfer-president`);
  check('회장 권한 다시 돌려받기', r.status === 200);
  if (viceRoleCode !== 'MEMBER') await prisma.membership.update({ where: { id: vice.member_id }, data: { role: viceRoleCode } });

  // 강퇴 → DB로 복구
  const kickTarget = members.filter((m) => m.role === '부원').at(-1);
  const kickRow = await prisma.membership.findUnique({ where: { id: kickTarget.member_id } });
  r = await call(t, 'DELETE', `/clubs/${CLUB}/members/${kickTarget.member_id}`, { reason: '점검 테스트' });
  const gone = !(await prisma.membership.findUnique({ where: { id: kickTarget.member_id } }));
  check('부원 강퇴', r.status === 200 && gone, kickTarget.name);
  await prisma.membership.create({ data: kickRow });
  await prisma.withdrawal.deleteMany({ where: { userId: kickRow.userId, clubId: CLUB, reason: { startsWith: '강퇴' } } });
  await prisma.notification.deleteMany({ where: { userId: kickRow.userId, title: { contains: '동아리에서 제외' } } });

  // ───── 회비 관리 ─────
  console.log('\n[회비 관리]');
  r = await call(t, 'GET', `/clubs/${CLUB}/fees?year=2026&month=9`);
  const sep = r.data || [];
  const paid = sep.filter((f) => f.is_paid).length;
  check('9월 회비 현황', r.status === 200 && sep.length > 0, `완납 ${paid} · 미납 ${sep.length - paid}`);
  r = await call(t, 'GET', `/clubs/${CLUB}/fees?year=2030&month=1`);
  check('미래 달은 빈 목록', r.status === 200 && r.data.length === 0);

  const unpaid = sep.filter((f) => !f.is_paid).slice(0, 2);
  if (unpaid.length) {
    r = await call(t, 'PATCH', `/clubs/${CLUB}/fees/${unpaid[0].fee_id}`, { is_paid: true });
    check('한 명 납부 처리', r.status === 200 && r.data.is_paid === true && !!r.data.paid_at, `${r.data?.member_name} ${r.data?.amount}원`);
    r = await call(t, 'PATCH', `/clubs/${CLUB}/fees/batch`, { fee_ids: unpaid.map((f) => f.fee_id), is_paid: false });
    check('여러 명 미납으로 되돌리기', r.status === 200 && r.data.length === unpaid.length && r.data.every((f) => !f.is_paid && f.paid_at === null));
  }
  r = await call(t, 'PATCH', `/clubs/${CLUB}/fees/batch`, { fee_ids: [999999], is_paid: true });
  check('다른 동아리/없는 기록은 막힘', r.status === 404);

  const beforeNoti = await prisma.notification.count({ where: { title: { contains: '9월 회비 납부 안내' } } });
  r = await call(t, 'POST', `/clubs/${CLUB}/fees/remind`, { year: 2026, month: 9 });
  check('미납자 알림 보내기', r.status === 200 && typeof r.data.sent_count === 'number', `${r.data?.sent_count}명`);
  await prisma.notification.deleteMany({ where: { title: { contains: '9월 회비 납부 안내' }, createdAt: { gte: new Date(Date.now() - 60_000) } } });
  check('테스트 알림 정리', (await prisma.notification.count({ where: { title: { contains: '9월 회비 납부 안내' } } })) === beforeNoti);

  r = await call(t, 'GET', `/clubs/${CLUB}/dues`);
  check('예전 회비 API(/dues) 동작', r.status === 200 && r.data.dues.every((d) => d.paid_at), `납부 ${r.data?.dues?.length}건, 합계 ${r.data?.total}원`);

  // ───── 장부 관리 ─────
  console.log('\n[장부 관리]');
  r = await call(t, 'GET', `/clubs/${CLUB}/ledgers?year=2026&month=9`);
  check('9월 장부', r.status === 200 && r.data.length > 0 && r.data.every((e) => e.transaction_date.startsWith('2026-09')), `${r.data?.length}건`);
  r = await call(t, 'GET', `/clubs/${CLUB}/ledgers?keyword=${encodeURIComponent('ㄱㅅ')}`);
  check('초성 검색(ㄱㅅ → 간식비)', r.status === 200 && r.data.some((e) => e.title.includes('간식')), r.data?.map((e) => e.title).join(', '));
  r = await call(t, 'POST', `/clubs/${CLUB}/ledgers`, { type: 'EXPENSE', transaction_date: '2026-11-30', amount: 12345, title: '점검용 지출' });
  const created = r.data;
  check('장부 작성', r.status === 201 && created.type === 'EXPENSE' && created.amount === 12345 && created.transaction_date === '2026-11-30');
  r = await call(t, 'GET', `/clubs/${CLUB}/ledgers/summary?year=2026&month=11`);
  check('월 합계', r.status === 200 && r.data.expense >= 12345, `수입 ${r.data?.income} / 지출 ${r.data?.expense} / 전체 잔액 ${r.data?.total_balance}`);
  r = await call(t, 'DELETE', `/clubs/${CLUB}/ledgers/${created.ledger_id}`);
  check('장부 삭제', r.status === 200);
  r = await call(t, 'POST', `/clubs/${CLUB}/ledgers`, { type: 'EXPENSE', amount: -5, title: 'x' });
  check('잘못된 금액은 막힘', r.status === 400);

  // ───── 게시판 ─────
  console.log('\n[게시판]');
  r = await call(t, 'POST', `/clubs/${CLUB}/posts`, { boardCategory: '홍보게시판', title: '점검용 글', content: '테스트' });
  const post = r.data;
  check('새 게시판(홍보게시판)에 글쓰기', r.status === 201 && post.boardCategory === '홍보게시판' && post.noticeType === 'none');

  r = await call(t, 'POST', `/clubs/${CLUB}/posts/${post.postId}/comments`, { content: '부모 댓글' });
  const parent = r.data.comments.find((c) => c.content === '부모 댓글');
  r = await call(t, 'POST', `/clubs/${CLUB}/posts/${post.postId}/comments`, { content: '답글', parentCommentId: parent.commentId });
  const reply = r.data.comments.find((c) => c.content === '답글');
  check('답글 달기', r.status === 201 && reply?.parentCommentId === parent.commentId && reply.isPostAuthor === true);
  r = await call(t, 'DELETE', `/clubs/${CLUB}/posts/${post.postId}/comments/${parent.commentId}`);
  const soft = r.data.comments.find((c) => c.commentId === parent.commentId);
  check('답글 있는 댓글 삭제 → "삭제된 댓글입니다"', soft?.isDeleted === true && soft.content === '삭제된 댓글입니다.' && r.data.commentCount === 1);
  r = await call(t, 'DELETE', `/clubs/${CLUB}/posts/${post.postId}/comments/${reply.commentId}`);
  check('마지막 답글 삭제 → 삭제 표시 댓글도 정리', r.status === 200 && r.data.comments.length === 0);

  r = await call(t, 'PATCH', `/clubs/${CLUB}/posts/${post.postId}/notice`, { noticeType: 'pinned' });
  check('필독 공지로 등록', r.status === 200 && r.data.noticeType === 'pinned');
  r = await call(t, 'GET', `/clubs/${CLUB}/posts-pinned`);
  check('필독은 최대 2개', r.status === 200 && r.data.length <= 2, `${r.data?.length}개`);
  r = await call(t, 'PATCH', `/clubs/${CLUB}/posts/${post.postId}/notice`, { noticeType: 'board' });
  check('게시판 공지로 변경', r.status === 200 && r.data.noticeType === 'board');

  r = await call(t, 'POST', `/clubs/${CLUB}/board-favorites/toggle`, { boardName: '자유게시판' });
  const wasOn = !r.data.isFavorite;
  check('즐겨찾기 토글', r.status === 200 && Array.isArray(r.data.favorites), JSON.stringify(r.data.favorites));
  r = await call(t, 'POST', `/clubs/${CLUB}/board-favorites/toggle`, { boardName: '자유게시판' });
  check('즐겨찾기 되돌리기', r.status === 200 && r.data.isFavorite === wasOn);
  r = await call(t, 'GET', `/clubs/${CLUB}/board-favorites`);
  check('즐겨찾기 목록', r.status === 200 && Array.isArray(r.data.favorites));

  const myUserId = me.user_id;
  r = await call(t, 'GET', `/clubs/${CLUB}/users/${myUserId}/board-activity`);
  check(
    '내 활동(작성글/댓글/좋아요)',
    r.status === 200 && r.data.user.is_me && Array.isArray(r.data.writtenPosts) && Array.isArray(r.data.likedPosts),
    `글 ${r.data?.writtenPosts?.length} · 댓글 ${r.data?.writtenComments?.length} · 좋아요 ${r.data?.likedPosts?.length}`,
  );
  r = await call(null, 'GET', `/clubs/${CLUB}/users/${myUserId}/board-activity`);
  check('다른 사람이 보면 좋아요/익명글 숨김', r.status === 200 && r.data.likedPosts.length === 0 && r.data.writtenPosts.every((p) => !p.isAnonymous));

  r = await call(t, 'DELETE', `/clubs/${CLUB}/posts/${post.postId}`);
  check('점검용 글 삭제', r.status === 200);

  // ───── 소식 댓글 답글 ─────
  console.log('\n[동아리 소식]');
  r = await call(t, 'GET', `/clubs/${CLUB}/news`);
  const news = (Array.isArray(r.data) ? r.data : r.data?.news || [])[0];
  if (news) {
    r = await call(t, 'POST', `/clubs/${CLUB}/news/${news.newsId}/comments`, { text: '점검 댓글' });
    const nc = r.data.comments.find((c) => c.content === '점검 댓글');
    r = await call(t, 'POST', `/clubs/${CLUB}/news/${news.newsId}/comments`, { text: '점검 답글', parentCommentId: nc.commentId, isAnonymous: true });
    const nr = r.data.comments.find((c) => c.content === '점검 답글');
    check('소식 답글 + 익명', nr?.parentCommentId === nc.commentId && nr.authorName === '익명');
    await call(t, 'DELETE', `/clubs/${CLUB}/news/${news.newsId}/comments/${nc.commentId}`);
    r = await call(t, 'DELETE', `/clubs/${CLUB}/news/${news.newsId}/comments/${nr.commentId}`);
    check('소식 댓글 정리', r.status === 200 && !r.data.comments.some((c) => c.commentId === nc.commentId || c.commentId === nr.commentId));
  } else {
    check('소식 글이 있어야 점검 가능', false);
  }

  // 테스트 중에 생긴 알림 정리 (직책 변경, 회장 위임, 답글)
  await prisma.notification.deleteMany({
    where: {
      createdAt: { gte: started },
      OR: [{ title: { contains: '직책이 변경' } }, { title: { contains: '회장 권한을 넘겨받' } }, { content: '"점검용 글"' }],
    },
  });

  console.log(`\n결과: ${pass}개 통과, ${fail}개 실패`);
  process.exitCode = fail ? 1 : 0;
}

main()
  .catch((e) => {
    console.error('\n점검 중 오류:', e.message);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
