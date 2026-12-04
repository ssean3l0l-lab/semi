// 회장 알림이 안 올 때 원인 확인 (아무것도 바꾸지 않음)
// 사용법 (backend 폴더에서): node scripts/check-notifications.js 회장이메일
require('dotenv').config();
const prisma = require('../src/lib/prisma');

async function main() {
  const email = process.argv[2];
  if (!email) {
    console.log('사용법: node scripts/check-notifications.js 회장이메일');
    return;
  }
  const user = await prisma.user.findFirst({
    where: { email },
    include: {
      memberships: { include: { club: { select: { id: true, name: true } } } },
      notificationSetting: true,
    },
  });
  if (!user) {
    console.log(`❌ ${email} 계정이 없어요.`);
    return;
  }
  console.log(`👤 ${user.name} (id ${user.id})`);
  const pres = user.memberships.filter((m) => m.role === 'PRESIDENT');
  console.log(`회장인 동아리: ${pres.length ? pres.map((m) => `${m.club.name}(id ${m.club.id})`).join(', ') : '없음 ← 이러면 새 지원서 알림을 못 받아요'}`);
  console.log(`가입한 동아리: ${user.memberships.map((m) => `${m.club.name}:${m.role}`).join(', ') || '없음'}`);

  const notes = await prisma.notification.findMany({ where: { userId: user.id }, orderBy: { id: 'desc' }, take: 5 });
  console.log(`\n최근 알림 ${notes.length}개:`);
  for (const n of notes) console.log(`  - [${n.type}] ${n.title} · ${n.createdAt.toISOString()} ${n.isRead ? '(읽음)' : '(안 읽음)'}`);

  if (pres.length) {
    const apps = await prisma.application.findMany({
      where: { clubId: { in: pres.map((m) => m.clubId) } },
      orderBy: { id: 'desc' },
      take: 5,
      include: { user: { select: { name: true } }, club: { select: { name: true } } },
    });
    console.log(`\n내 동아리에 온 최근 지원서 ${apps.length}개:`);
    for (const a of apps) console.log(`  - [${a.club.name}] ${a.user.name} · ${a.status} · ${a.createdAt.toISOString()}`);
  }
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
