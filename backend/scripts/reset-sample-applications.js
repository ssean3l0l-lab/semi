// 예시(가짜) 학생들의 동아리 지원서 지우기 — 모든 동아리
// 사용법 (backend 폴더에서):
//   node scripts/reset-sample-applications.js        → 지울 목록만 보여 줌 (아무것도 안 지움)
//   node scripts/reset-sample-applications.js --yes  → 실제로 지움 (되돌릴 수 없음)
//
// "예시 학생" = 처음에 넣어 둔 시드 학생 = 학교 메일(email)이 없는 계정
// 학교 메일로 가입한 실제 사용자의 지원서와, 이미 부원이 된 사람(멤버십)은 건드리지 않음
require('dotenv').config();
const prisma = require('../src/lib/prisma');

async function main() {
  const where = { user: { email: null } };
  const apps = await prisma.application.findMany({
    where,
    include: { user: { select: { name: true, stId: true } }, club: { select: { name: true } } },
    orderBy: [{ clubId: 'asc' }, { id: 'asc' }],
  });
  const keep = await prisma.application.count({ where: { user: { email: { not: null } } } });

  if (!apps.length) {
    console.log(`지울 예시 학생 지원서가 없어요. (실제 사용자 지원서 ${keep}건은 그대로)`);
    return;
  }

  console.log(`예시 학생 지원서 ${apps.length}건:`);
  for (const a of apps) {
    console.log(`  - [${a.club.name}] ${a.user.name} (${a.user.stId}) · ${a.status}`);
  }
  console.log(`실제 사용자 지원서 ${keep}건은 그대로 둬요.`);

  if (!process.argv.includes('--yes')) {
    console.log('\n아직 아무것도 지우지 않았어요. 지우려면 끝에 --yes 를 붙여 다시 실행하세요.');
    return;
  }
  const { count } = await prisma.application.deleteMany({ where });
  console.log(`\n✅ ${count}건 지웠어요.`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
