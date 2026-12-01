// 동아리 게시판 (ClubBoardScreen, ClubPostDetailScreen, ClubPostWriteScreen)
// /api/clubs/:clubId/... 아래에 붙음
// - 읽기: 누구나 (로그인하면 좋아요 여부까지 표시)
// - 글/댓글 쓰기: 로그인한 사용자 (자유게시판에 비회원 지원 문의 글이 있어서)
// - 공지사항 작성 / 상단 고정: 회장만
const express = require('express');
const prisma = require('../lib/prisma');
const { ah, HttpError, toId, requireFields } = require('../lib/http');
const { asArray, cleanStringArray } = require('../lib/json');
const { requireAuth, optionalAuth, getMembership, assertClubExists } = require('../middleware/auth');
const { notify } = require('../lib/notify');
const { resolveParentId, removeComment } = require('../lib/comments');
const s = require('../lib/serializers');

const router = express.Router({ mergeParams: true });

// 게시판 종류 (팀 화면 BoardRepository.defaultBoardCategories + 예전 이름)
const CATEGORIES = ['공지사항', '자유게시판', '질문게시판', '정보 공유 게시판', '홍보게시판', '정보공유'];
// 띄어쓰기/접미사 차이 맞추기 ("정보공유" = "정보 공유 게시판")
const INFO_NAMES = ['정보공유', '정보공유게시판', '정보 공유 게시판'];
function categoryFilter(name) {
  const n = String(name).trim();
  return INFO_NAMES.includes(n) ? { in: ['정보공유', '정보 공유 게시판'] } : n;
}
function normalizeCategory(name) {
  if (name === undefined || name === null) return null;
  const n = String(name).trim();
  if (INFO_NAMES.includes(n)) return '정보 공유 게시판';
  return CATEGORIES.includes(n) ? n : null;
}

const MAX_PINNED = 2; // 필독 공지는 동아리당 최대 2개

// 필독 공지가 2개를 넘으면 가장 오래된 필독을 "게시판 공지"로 바꿈 (트랜잭션 안에서 호출)
async function enforcePinnedLimit(tx, clubId, keepPostId) {
  const others = await tx.post.findMany({
    where: { clubId, isPinned: true, NOT: { id: keepPostId } },
    orderBy: { createdAt: 'asc' },
    select: { id: true },
  });
  const overflow = others.length - (MAX_PINNED - 1);
  if (overflow > 0) {
    await tx.post.updateMany({
      where: { id: { in: others.slice(0, overflow).map((p) => p.id) } },
      data: { isPinned: false, isNotice: true },
    });
  }
}

// noticeType("pinned" | "board" | "none") → DB 값
function noticeFlags(type, boardCategory) {
  if (type === 'pinned') return { isPinned: true, isNotice: true };
  if (type === 'board') return { isPinned: false, isNotice: true };
  return { isPinned: false, isNotice: boardCategory === '공지사항' };
}

function postInclude(me) {
  // 로그인한 경우 내 좋아요만 가져와서 isLiked 계산
  const myLike = me ? { where: { userId: me }, select: { userId: true } } : false;
  return {
    author: { select: { name: true } },
    _count: { select: { likes: true, comments: true } },
    likes: myLike,
    comments: {
      orderBy: { createdAt: 'asc' },
      include: {
        author: { select: { name: true } },
        _count: { select: { likes: true } },
        likes: myLike,
      },
    },
  };
}

// 첨부파일 목록 정리 (업로드 API가 돌려준 값 그대로 받으면 됨)
function cleanAttachments(value) {
  return asArray(value)
    .filter((a) => a && a.fileUrl)
    .map((a) => ({
      fileName: String(a.fileName || 'file'),
      fileUrl: String(a.fileUrl),
      fileSizeBytes: Number(a.fileSizeBytes) || 0,
      mimeType: String(a.mimeType || 'application/octet-stream'),
      type: a.type === 'image' ? 'image' : 'file',
    }));
}

async function isPresident(userId, clubId) {
  const m = await getMembership(userId, clubId);
  return m?.role === 'PRESIDENT';
}

async function findPost(clubId, postId) {
  const p = await prisma.post.findFirst({ where: { id: postId, clubId } });
  if (!p) throw new HttpError(404, '게시글을 찾을 수 없습니다.');
  return p;
}

async function loadPost(postId, me) {
  return prisma.post.findUnique({ where: { id: postId }, include: postInclude(me) });
}

// GET /api/clubs/:clubId/posts?category=자유게시판  — 게시글 목록 (고정글 → 최신순)
router.get(
  '/posts',
  optionalAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertClubExists(clubId);
    const where = { clubId };
    if (req.query.category && req.query.category !== '전체') where.boardCategory = categoryFilter(req.query.category);
    if (req.query.q) {
      const q = String(req.query.q);
      where.OR = [{ title: { contains: q } }, { content: { contains: q } }];
    }
    const posts = await prisma.post.findMany({
      where,
      include: postInclude(req.user?.id),
      orderBy: [{ isPinned: 'desc' }, { createdAt: 'desc' }],
    });
    res.json(posts.map((p) => s.post(p, req.user?.id)));
  }),
);

// GET /api/clubs/:clubId/posts/:postId — 게시글 상세 (조회수 +1)
router.get(
  '/posts/:postId',
  optionalAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    await findPost(clubId, postId);
    await prisma.post.update({ where: { id: postId }, data: { viewCount: { increment: 1 } } });
    res.json(s.post(await loadPost(postId, req.user?.id), req.user?.id));
  }),
);

// POST /api/clubs/:clubId/posts — 글 작성 (CreatePostRequestDto)
// { boardCategory, title, content, tags[], attachments[], isPinned, isAnonymous }
router.post(
  '/posts',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const club = await assertClubExists(clubId);
    requireFields(req.body, ['title', 'content']);

    const boardCategory = normalizeCategory(req.body.boardCategory) ?? '자유게시판';
    // noticeType 을 보내면 그 값, 아니면 예전 방식(isPinned)
    const type = ['pinned', 'board', 'none'].includes(req.body.noticeType)
      ? req.body.noticeType
      : req.body.isPinned
        ? 'pinned'
        : 'none';
    const { isPinned, isNotice } = noticeFlags(type, boardCategory);
    const president = await isPresident(req.user.id, clubId);
    if (isNotice && !president) throw new HttpError(403, '공지사항 작성과 공지 등록은 회장만 할 수 있습니다.');

    const created = await prisma.$transaction(async (tx) => {
      const post = await tx.post.create({
        data: {
          clubId,
          authorId: req.user.id,
          boardCategory,
          title: String(req.body.title).trim(),
          content: String(req.body.content),
          tags: cleanStringArray(req.body.tags),
          attachments: cleanAttachments(req.body.attachments),
          isPinned,
          isNotice,
          isAnonymous: !isNotice && !!req.body.isAnonymous,
          viewCount: 1,
        },
      });
      if (isPinned) await enforcePinnedLimit(tx, clubId, post.id);
      return post;
    });

    // 공지사항이면 회원들에게 알림
    if (isNotice) {
      const members = await prisma.membership.findMany({ where: { clubId, NOT: { userId: req.user.id } } });
      await notify(
        members.map((m) => m.userId),
        { type: '동아리 활동', title: `<${club.name}> 새 공지사항`, content: created.title },
      );
    }

    res.status(201).json(s.post(await loadPost(created.id, req.user.id), req.user.id));
  }),
);

// PATCH /api/clubs/:clubId/posts/:postId — 글 수정 (작성자)
router.patch(
  '/posts/:postId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const p = await findPost(clubId, postId);
    if (p.authorId !== req.user.id) throw new HttpError(403, '작성자만 수정할 수 있습니다.');

    const data = {};
    if (req.body.title !== undefined) data.title = String(req.body.title).trim();
    if (req.body.content !== undefined) data.content = String(req.body.content);
    if (req.body.tags !== undefined) data.tags = cleanStringArray(req.body.tags);
    if (req.body.attachments !== undefined) data.attachments = cleanAttachments(req.body.attachments);
    const nextCategory = normalizeCategory(req.body.boardCategory);
    if (nextCategory) {
      if (nextCategory === '공지사항' && !(await isPresident(req.user.id, clubId))) {
        throw new HttpError(403, '공지사항은 회장만 작성할 수 있습니다.');
      }
      data.boardCategory = nextCategory;
      data.isNotice = nextCategory === '공지사항' || p.isPinned || p.isNotice;
    }
    if (data.title === '') throw new HttpError(400, '제목을 입력해 주세요.');

    await prisma.post.update({ where: { id: postId }, data });
    res.json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// DELETE /api/clubs/:clubId/posts/:postId — 글 삭제 (작성자 또는 회장)
router.delete(
  '/posts/:postId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const p = await findPost(clubId, postId);
    if (p.authorId !== req.user.id && !(await isPresident(req.user.id, clubId))) {
      throw new HttpError(403, '작성자 또는 회장만 삭제할 수 있습니다.');
    }
    await prisma.post.delete({ where: { id: postId } });
    res.json({ ok: true });
  }),
);

// POST /api/clubs/:clubId/posts/:postId/like — 좋아요 토글
router.post(
  '/posts/:postId/like',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    await findPost(clubId, postId);
    const key = { userId_postId: { userId: req.user.id, postId } };
    const existing = await prisma.postLike.findUnique({ where: key });
    if (existing) await prisma.postLike.delete({ where: key });
    else await prisma.postLike.create({ data: { userId: req.user.id, postId } });
    res.json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// POST /api/clubs/:clubId/posts/:postId/pin — 필독 고정 토글 (회장, 동아리당 최대 2개 — 넘으면 가장 오래된 필독이 게시판 공지로)
router.post(
  '/posts/:postId/pin',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const p = await findPost(clubId, postId);
    if (!(await isPresident(req.user.id, clubId))) throw new HttpError(403, '회장만 고정할 수 있습니다.');

    const nextPinned = !p.isPinned;
    await prisma.$transaction(async (tx) => {
      await tx.post.update({
        where: { id: postId },
        data: { isPinned: nextPinned, isNotice: nextPinned ? true : p.boardCategory === '공지사항' },
      });
      if (nextPinned) await enforcePinnedLimit(tx, clubId, postId);
    });
    res.json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// PATCH /api/clubs/:clubId/posts/:postId/notice — 공지 종류 바꾸기 (회장)
// { noticeType: "pinned"(필독) | "board"(게시판 공지) | "none"(공지 해제) }
router.patch(
  '/posts/:postId/notice',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const p = await findPost(clubId, postId);
    if (!(await isPresident(req.user.id, clubId))) throw new HttpError(403, '회장만 공지를 등록할 수 있습니다.');
    const type = req.body.noticeType;
    if (!['pinned', 'board', 'none'].includes(type)) {
      throw new HttpError(400, 'noticeType 은 pinned, board, none 중 하나여야 합니다.');
    }
    await prisma.$transaction(async (tx) => {
      await tx.post.update({ where: { id: postId }, data: { ...noticeFlags(type, p.boardCategory), isAnonymous: type === 'none' ? p.isAnonymous : false } });
      if (type === 'pinned') await enforcePinnedLimit(tx, clubId, postId);
    });
    res.json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// GET /api/clubs/:clubId/posts-pinned — 필독 공지 목록 (최대 2개)
router.get(
  '/posts-pinned',
  optionalAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertClubExists(clubId);
    const posts = await prisma.post.findMany({
      where: { clubId, isPinned: true },
      include: postInclude(req.user?.id),
      orderBy: { createdAt: 'desc' },
    });
    res.json(posts.map((p) => s.post(p, req.user?.id)));
  }),
);

// POST /api/clubs/:clubId/posts/:postId/comments — 댓글/답글 작성  { content, isAnonymous, parentCommentId? }
router.post(
  '/posts/:postId/comments',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const p = await findPost(clubId, postId);
    requireFields(req.body, ['content']);
    const { parentId, parent } = await resolveParentId('comment', 'postId', postId, req.body.parentCommentId);

    await prisma.comment.create({
      data: {
        postId,
        parentId,
        authorId: req.user.id,
        content: String(req.body.content).trim(),
        isAnonymous: !!req.body.isAnonymous,
      },
    });

    if (parent && parent.authorId !== req.user.id) {
      await notify(parent.authorId, { type: '동아리 활동', title: '내 댓글에 답글이 달렸어요', content: `"${p.title}"` });
    }
    if (p.authorId !== req.user.id && p.authorId !== parent?.authorId) {
      await notify(p.authorId, {
        type: '동아리 활동',
        title: '내 글에 새 댓글이 달렸어요',
        content: `"${p.title}"`,
      });
    }
    res.status(201).json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// DELETE /api/clubs/:clubId/posts/:postId/comments/:commentId — 댓글 삭제 (작성자 또는 회장)
// 답글이 달린 댓글은 "삭제된 댓글입니다"로 남고, 답글이 없으면 바로 삭제
router.delete(
  '/posts/:postId/comments/:commentId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const commentId = toId(req.params.commentId, 'commentId');
    await findPost(clubId, postId);
    const c = await prisma.comment.findFirst({ where: { id: commentId, postId } });
    if (!c) throw new HttpError(404, '댓글을 찾을 수 없습니다.');
    if (c.isDeleted) throw new HttpError(400, '이미 삭제된 댓글입니다.');
    if (c.authorId !== req.user.id && !(await isPresident(req.user.id, clubId))) {
      throw new HttpError(403, '작성자 또는 회장만 삭제할 수 있습니다.');
    }
    await removeComment('comment', c);
    res.json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// POST /api/clubs/:clubId/posts/:postId/comments/:commentId/like — 댓글 좋아요 토글
router.post(
  '/posts/:postId/comments/:commentId/like',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const postId = toId(req.params.postId, 'postId');
    const commentId = toId(req.params.commentId, 'commentId');
    await findPost(clubId, postId);
    const c = await prisma.comment.findFirst({ where: { id: commentId, postId } });
    if (!c) throw new HttpError(404, '댓글을 찾을 수 없습니다.');
    if (c.isDeleted) throw new HttpError(400, '삭제된 댓글입니다.');

    const key = { userId_commentId: { userId: req.user.id, commentId } };
    const existing = await prisma.commentLike.findUnique({ where: key });
    if (existing) await prisma.commentLike.delete({ where: key });
    else await prisma.commentLike.create({ data: { userId: req.user.id, commentId } });
    res.json(s.post(await loadPost(postId, req.user.id), req.user.id));
  }),
);

// ───────── 게시글 임시저장 (내 것만 보임) ─────────

// GET /api/clubs/:clubId/post-drafts
router.get(
  '/post-drafts',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const drafts = await prisma.postDraft.findMany({
      where: { clubId, authorId: req.user.id },
      orderBy: { savedAt: 'desc' },
    });
    res.json(drafts.map(s.postDraft));
  }),
);

// POST /api/clubs/:clubId/post-drafts  { boardCategory, title, content, tags[], attachments[], isPinned }
router.post(
  '/post-drafts',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertClubExists(clubId);
    const draft = await prisma.postDraft.create({
      data: {
        clubId,
        authorId: req.user.id,
        boardCategory: CATEGORIES.includes(req.body.boardCategory) ? req.body.boardCategory : null,
        title: String(req.body.title || '').trim() || '(제목 없음)',
        content: String(req.body.content || ''),
        tags: cleanStringArray(req.body.tags),
        attachments: cleanAttachments(req.body.attachments),
        isPinned: !!req.body.isPinned,
      },
    });
    res.status(201).json(s.postDraft(draft));
  }),
);

// DELETE /api/clubs/:clubId/post-drafts/:draftId
router.delete(
  '/post-drafts/:draftId',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const draftId = toId(req.params.draftId, 'draftId');
    const { count } = await prisma.postDraft.deleteMany({ where: { id: draftId, clubId, authorId: req.user.id } });
    if (!count) throw new HttpError(404, '임시저장 글을 찾을 수 없습니다.');
    res.json({ ok: true });
  }),
);

// ───────── 게시판 즐겨찾기 (ClubBoardDrawer 의 ★) ─────────

async function favoriteNames(userId, clubId) {
  const list = await prisma.boardFavorite.findMany({ where: { userId, clubId }, orderBy: { createdAt: 'asc' } });
  return list.map((f) => f.boardName);
}

// GET /api/clubs/:clubId/board-favorites — 내가 즐겨찾기한 게시판 이름 목록
router.get(
  '/board-favorites',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertClubExists(clubId);
    res.json({ favorites: await favoriteNames(req.user.id, clubId) });
  }),
);

// POST /api/clubs/:clubId/board-favorites/toggle — 즐겨찾기 켜기/끄기  { boardName: "자유게시판" }
router.post(
  '/board-favorites/toggle',
  requireAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    await assertClubExists(clubId);
    const raw = String(req.body.boardName ?? req.body.board_name ?? '').trim();
    if (!raw) throw new HttpError(400, 'boardName 이 필요합니다.');
    const boardName = INFO_NAMES.includes(raw) ? '정보 공유 게시판' : raw;
    if (boardName.length > 50) throw new HttpError(400, '게시판 이름이 너무 깁니다.');

    const key = { userId_clubId_boardName: { userId: req.user.id, clubId, boardName } };
    const existing = await prisma.boardFavorite.findUnique({ where: key });
    if (existing) await prisma.boardFavorite.delete({ where: key });
    else await prisma.boardFavorite.create({ data: { userId: req.user.id, clubId, boardName } });

    res.json({ boardName, isFavorite: !existing, favorites: await favoriteNames(req.user.id, clubId) });
  }),
);

// ───────── 작성자 프로필 / 내 활동 (BoardUserProfileScreen) ─────────

// GET /api/clubs/:clubId/users/:userId/board-activity — 이 동아리 게시판에서의 활동
// { user, writtenPosts, writtenComments: [{ post, comment }], commentedPosts, likedPosts }
// 다른 사람의 프로필을 볼 때는 익명으로 쓴 글/댓글은 빠짐
router.get(
  '/users/:userId/board-activity',
  optionalAuth,
  ah(async (req, res) => {
    const clubId = toId(req.params.clubId, 'clubId');
    const userId = toId(req.params.userId, 'userId');
    await assertClubExists(clubId);
    const target = await prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, name: true, department: true, profileImg: true },
    });
    if (!target) throw new HttpError(404, '사용자를 찾을 수 없습니다.');

    const me = req.user?.id;
    const isMe = me === userId;
    const hideAnon = isMe ? {} : { isAnonymous: false };
    const include = postInclude(me);
    const order = { createdAt: 'desc' };

    const [written, myComments, liked] = await Promise.all([
      prisma.post.findMany({ where: { clubId, authorId: userId, ...hideAnon }, include, orderBy: order }),
      prisma.comment.findMany({
        where: { authorId: userId, isDeleted: false, post: { clubId }, ...hideAnon },
        include: { author: { select: { name: true } }, _count: { select: { likes: true } }, likes: me ? { where: { userId: me }, select: { userId: true } } : false },
        orderBy: order,
      }),
      // 좋아요한 글은 본인만 볼 수 있음
      isMe
        ? prisma.post.findMany({ where: { clubId, likes: { some: { userId } } }, include, orderBy: order })
        : Promise.resolve([]),
    ]);

    const postIds = [...new Set(myComments.map((c) => c.postId))];
    const commentedRaw = postIds.length
      ? await prisma.post.findMany({ where: { id: { in: postIds } }, include, orderBy: order })
      : [];
    const commented = commentedRaw.map((p) => s.post(p, me));
    const byId = new Map(commented.map((p) => [p.postId, p]));
    const authorOf = new Map(commentedRaw.map((p) => [p.id, p.authorId]));

    res.json({
      user: {
        user_id: target.id,
        name: target.name,
        department: target.department ?? '',
        profile_img: target.profileImg,
        is_me: isMe,
      },
      counts: { posts: written.length, comments: myComments.length },
      writtenPosts: written.map((p) => s.post(p, me)),
      writtenComments: myComments.map((c) => ({ post: byId.get(c.postId), comment: s.comment(c, me, authorOf.get(c.postId)) })),
      commentedPosts: commented,
      likedPosts: liked.map((p) => s.post(p, me)),
    });
  }),
);

module.exports = router;
