// 처음에 넣어 둔 예시 동아리 소식을 동아리마다 어울리는 소식 2개로 바꾸기 (모든 동아리)
// 사용법 (backend 폴더에서):
//   node scripts/refresh-sample-news.js        → 바꿀 내용만 보여 줌 (아무것도 안 바꿈)
//   node scripts/refresh-sample-news.js --yes  → 실제로 바꿈
//
// - 지우는 것: 예시 소식("○○ 동아리 활동 소식입니다…", 디포스 예시 2개)과, 이 스크립트가 예전에 넣은 소식
// - 회장이 직접 올린 소식은 건드리지 않음
// - 새 소식 내용/사진: prisma/seed-data/news.json (사진은 앱에 들어 있는 assets/images/news_*.png)
require('dotenv').config();
const prisma = require('../src/lib/prisma');
const NEWS = require('../prisma/seed-data/news.json');

const OLD_FIXED = [
  '🔥 오늘자 중앙동아리 신입 부원 1차 오리엔테이션 현장!',
  '이번 주 버스킹 라인업 공개합니다!',
];
const NEW_CONTENTS = new Set(Object.values(NEWS).flat().map((n) => n.content));

function isSample(content) {
  return (
    /동아리 활동 소식입니다\. 많은 관심 부탁드립니다!/.test(content) ||
    OLD_FIXED.some((t) => content.startsWith(t)) ||
    NEW_CONTENTS.has(content)
  );
}

async function main() {
  const apply = process.argv.includes('--yes');
  const clubs = await prisma.club.findMany({ orderBy: { id: 'asc' }, select: { id: true, name: true } });
  let removeIds = [];
  const plans = [];

  for (const club of clubs) {
    const items = NEWS[String(club.id)];
    const existing = await prisma.newsPost.findMany({ where: { clubId: club.id }, select: { id: true, content: true, authorId: true } });
    const samples = existing.filter((n) => isSample(n.content));
    const president = await prisma.membership.findFirst({ where: { clubId: club.id, role: 'PRESIDENT' }, select: { userId: true } });
    const authorId = president?.userId ?? samples[0]?.authorId;

    console.log(`\n[${club.id}] ${club.name}`);
    console.log(`  예시 소식 ${samples.length}개 지움 · 회장이 올린 소식 ${existing.length - samples.length}개 그대로`);
    if (!items) {
      console.log('  (새 소식 내용 없음 → 이 동아리는 건너뜀)');
      continue;
    }
    if (!authorId) {
      console.log('  ⚠️ 회장이 없어서 건너뜀');
      continue;
    }
    removeIds = removeIds.concat(samples.map((n) => n.id));
    for (const it of items) {
      console.log(`  + ${it.content.slice(0, 40)}…`);
      plans.push({ clubId: club.id, authorId, ...it });
    }
  }

  console.log(`\n합계: 예시 소식 ${removeIds.length}개 삭제, 새 소식 ${plans.length}개 추가`);
  if (!apply) {
    console.log('아직 아무것도 바꾸지 않았어요. 바꾸려면 끝에 --yes 를 붙여 다시 실행하세요.');
    return;
  }

  const now = Date.now();
  await prisma.$transaction([
    prisma.newsPost.deleteMany({ where: { id: { in: removeIds } } }),
    ...plans.map((p, i) =>
      prisma.newsPost.create({
        data: {
          clubId: p.clubId,
          authorId: p.authorId,
          content: p.content,
          images: p.images,
          createdAt: new Date(now - p.daysAgo * 86400000 - (i % 5) * 3600000 - 600000),
        },
      }),
    ),
  ]);
  console.log('✅ 바꿨어요.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
