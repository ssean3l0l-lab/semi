// 댓글 공통 처리 (게시판 댓글 comments, 소식 댓글 news_comments)
// - 답글은 한 단계만: 답글에 답글을 달면 원래 댓글 밑으로 붙음
// - 답글이 달린 댓글을 지우면 "삭제된 댓글입니다"로 남기고(소프트 삭제), 답글이 없으면 바로 삭제
const prisma = require('./prisma');
const { HttpError } = require('./http');

// parentCommentId 값을 확인하고, 실제로 붙일 부모 댓글 id를 돌려줌 (없으면 null)
// model: 'comment' | 'newsComment',  ownerKey: 'postId' | 'newsId'
async function resolveParentId(model, ownerKey, ownerId, rawParentId) {
  if (rawParentId === undefined || rawParentId === null || rawParentId === '') return { parentId: null, parent: null };
  const id = Number(rawParentId);
  if (!Number.isInteger(id) || id <= 0) throw new HttpError(400, 'parentCommentId 값이 올바르지 않습니다.');
  const parent = await prisma[model].findFirst({ where: { id, [ownerKey]: ownerId } });
  if (!parent) throw new HttpError(404, '답글을 달 댓글을 찾을 수 없습니다.');
  if (parent.isDeleted) throw new HttpError(400, '삭제된 댓글에는 답글을 달 수 없습니다.');
  const rootId = parent.parentId ?? parent.id;
  const root = rootId === parent.id ? parent : await prisma[model].findUnique({ where: { id: rootId } });
  if (root?.isDeleted) throw new HttpError(400, '삭제된 댓글에는 답글을 달 수 없습니다.');
  return { parentId: rootId, parent };
}

// 댓글 삭제 — 답글이 남아 있으면 소프트 삭제, 아니면 진짜 삭제
// 마지막 답글이 지워져서 "삭제된 댓글"만 남으면 그것도 같이 정리
async function removeComment(model, comment) {
  const replyCount = await prisma[model].count({ where: { parentId: comment.id, isDeleted: false } });
  if (replyCount > 0) {
    await prisma[model].update({ where: { id: comment.id }, data: { isDeleted: true, content: '' } });
    return;
  }
  await prisma[model].delete({ where: { id: comment.id } }); // 지워진 답글도 Cascade로 같이 삭제
  if (comment.parentId) {
    const parent = await prisma[model].findUnique({ where: { id: comment.parentId } });
    if (parent?.isDeleted) {
      const left = await prisma[model].count({ where: { parentId: parent.id, isDeleted: false } });
      if (left === 0) await prisma[model].delete({ where: { id: parent.id } });
    }
  }
}

module.exports = { resolveParentId, removeComment };
