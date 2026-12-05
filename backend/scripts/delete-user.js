// 사용자 한 명을 완전히 지우기 (로그인·회원가입 흔적까지)
// 사용법 (backend 폴더에서):
//   node scripts/delete-user.js 학교메일         → 지울 내용만 보여 줌 (아무것도 안 지움)
//   node scripts/delete-user.js 학교메일 --yes   → 실제로 지움 (되돌릴 수 없음)
//
// 지우는 것: 계정(학번·이름·학과), 동아리 가입·지원서, 쓴 글·댓글·좋아요·소식, 알림, 설문, 회비·장부 기록,
//           동아리 개설 요청, 로그인 인증 코드 기록
// (계정을 지우면 DB 설정(onDelete: Cascade)에 따라 딸린 기록이 함께 지워짐)
require('dotenv').config();
const prisma = require('../src/lib/prisma');

async function main() {
  const email = (process.argv[2] || '').trim().toLowerCase();
  if (!email || email.startsWith('--')) {
    console.log('사용법: node scripts/delete-user.js 학교메일 [--yes]');
    return;
  }
  const user = await prisma.user.findFirst({
    where: { email: { equals: email, mode: 'insensitive' } },
    include: {
      memberships: { include: { club: { select: { name: true } } } },
      _count: {
        select: {
          applications: true, posts: true, comments: true, newsPosts: true, newsComments: true,
          notifications: true, surveyResponses: true, accountBooks: true, dues: true, clubCreateRequests: true,
        },
      },
    },
  });
  const codes = await prisma.emailVerification.count({ where: { email: { equals: email, mode: 'insensitive' } } });

  if (!user && !codes) {
    console.log(`${email} 로 가입하거나 로그인한 기록이 없어요.`);
    return;
  }
  if (user) {
    const c = user._count;
    console.log(`👤 ${user.name} · 학번 ${user.stId} · ${user.department ?? '학과 없음'} (id ${user.id})`);
    console.log(`  가입한 동아리: ${user.memberships.map((m) => `${m.club.name}(${m.role})`).join(', ') || '없음'}`);
    console.log(`  지원서 ${c.applications} · 게시글 ${c.posts} · 댓글 ${c.comments} · 소식 ${c.newsPosts} · 소식 댓글 ${c.newsComments}`);
    console.log(`  알림 ${c.notifications} · 설문 ${c.surveyResponses} · 장부 ${c.accountBooks} · 회비 ${c.dues} · 개설 요청 ${c.clubCreateRequests}`);
    const pres = user.memberships.filter((m) => m.role === 'PRESIDENT');
    if (pres.length) console.log(`  ⚠️ ${pres.map((m) => m.club.name).join(', ')} 회장이에요. 지우면 그 동아리는 회장이 없어져요.`);
  } else {
    console.log('계정은 없고 로그인 인증 코드 기록만 있어요.');
  }
  console.log(`  로그인 인증 코드 기록 ${codes}개`);

  if (!process.argv.includes('--yes')) {
    console.log('\n아직 아무것도 지우지 않았어요. 지우려면 끝에 --yes 를 붙여 다시 실행하세요.');
    return;
  }
  await prisma.$transaction([
    ...(user ? [prisma.user.delete({ where: { id: user.id } })] : []),
    prisma.emailVerification.deleteMany({ where: { email: { equals: email, mode: 'insensitive' } } }),
  ]);
  console.log(`\n✅ ${email} 의 계정과 흔적을 모두 지웠어요. 이 메일로 다시 로그인하면 처음 가입하는 것처럼 진행돼요.`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
