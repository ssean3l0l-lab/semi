import '../models/board_post_models.dart';

class BoardRepository {
  BoardRepository._();

  static final BoardRepository instance = BoardRepository._();

  /// 필독 공지 최대 개수 제한 (게시판 공지는 무제한)
  static const int maxPinnedNotices = 2;

  /// 동아리 게시판 카테고리 표준 목록 (DB club_board_categories 테이블과 매핑)
  static const List<String> defaultBoardCategories = [
    '자유게시판',
    '정보 공유 게시판',
    '질문게시판',
    '홍보게시판',
  ];

  final Map<int, List<BoardPostModel>> _postsByClub = {};
  final Map<int, List<BoardPostDraftModel>> _draftsByClub = {};
  final Map<String, Set<String>> _favoriteBoardsByUser = {};

  int _nextPostId = 1000;
  int _nextCommentId = 5000;
  int _nextDraftId = 9000;

  /// 게시판명 정규화 (띄어쓰기/접미사 차이로 인한 누락 방지)
  static String normalizeBoardName(String name) {
    final trimmed = name.trim();
    if (trimmed == '정보공유' || trimmed == '정보공유게시판') {
      return '정보 공유 게시판';
    }
    return trimmed;
  }

  void _ensureClubSeeded(int clubId, {String? clubName}) {
    if (_postsByClub.containsKey(clubId)) return;
    final displayClub = (clubName != null && clubName.trim().isNotEmpty)
        ? clubName.trim()
        : '동아리';

    _postsByClub[clubId] = [
      BoardPostModel(
        postId: 101,
        clubId: clubId,
        boardCategory: '자유게시판',
        title: '[$displayClub] 2026학년도 2학기 정기 활동 및 회비 납부 안내',
        content:
            '안녕하세요! $displayClub 임원진입니다.\n이번 학기 정기 모임 일정과 회비 납부 계좌를 안내해 드립니다. 부원 여러분께서는 기한 내 확인 부탁드립니다.',
        authorName: '회장 김신구',
        createdAt: DateTime(2026, 11, 20, 14, 30),
        viewCount: 84,
        likeCount: 22,
        isLiked: false,
        noticeType: BoardNoticeType.pinned,
        tags: const ['필독', '정기모임', '공지'],
        attachments: const [
          BoardAttachmentModel(
            attachmentId: 1,
            fileName: '2026_활동보고서.pdf',
            fileUrl: 'https://shingu.club/files/2026_활동보고서.pdf',
            fileSizeBytes: 2516582,
            mimeType: 'application/pdf',
            type: BoardAttachmentType.file,
          ),
        ],
        comments: [
          BoardCommentModel(
            commentId: 201,
            postId: 101,
            authorName: '유현우',
            isPostAuthor: false,
            content: '확인했습니다! 이번 주 정기 모임에도 꼭 참석하겠습니다.',
            createdAt: DateTime(2026, 11, 20, 15, 10),
            likeCount: 3,
            isLiked: false,
          ),
        ],
      ),
      BoardPostModel(
        postId: 102,
        clubId: clubId,
        boardCategory: '정보 공유 게시판',
        title: '스터디 자료 및 프로젝트 세팅 가이드 공유합니다',
        content: '이번 주 진행한 스터디 정리본과 개발 환경 세팅 자료 공유합니다. 궁금한 점은 댓글로 남겨주세요!',
        authorName: '유현우',
        createdAt: DateTime(2026, 11, 22, 18, 15),
        viewCount: 41,
        likeCount: 16,
        isLiked: false,
        noticeType: BoardNoticeType.board,
        tags: const ['스터디', '자료공유'],
        attachments: const [
          BoardAttachmentModel(
            attachmentId: 2,
            fileName: 'news1.png',
            fileUrl: 'assets/images/news1.png',
            fileSizeBytes: 1843200,
            mimeType: 'image/png',
            type: BoardAttachmentType.image,
          ),
        ],
        comments: const [],
      ),
      BoardPostModel(
        postId: 103,
        clubId: clubId,
        boardCategory: '질문게시판',
        title: '다음 주 교내 행사 부스 운영 시간 아시는 분 계신가요?',
        content: '오전 수업이 있어서 12시쯤 합류할 것 같은데 몇 시부터 준비 시작하는지 궁금합니다!',
        authorName: '이수민',
        isAnonymous: true,
        createdAt: DateTime(2026, 11, 23, 16, 20),
        viewCount: 19,
        likeCount: 4,
        isLiked: false,
        noticeType: BoardNoticeType.none,
        tags: const ['질문'],
        comments: const [],
      ),
    ];
  }

  /// 필독 공지 최대 2개 제한 적용 (초과 시 가장 오래된 필독을 일반 게시판 공지로 전환)
  void _enforcePinnedLimit(List<BoardPostModel> list, {int? excludePostId}) {
    final pinnedList = list
        .where((p) => p.isPinned && p.postId != excludePostId)
        .toList();

    if (pinnedList.length < maxPinnedNotices) return;

    // 가장 오래된 필독 공지부터 해제 대상
    pinnedList.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final overflowCount = pinnedList.length - (maxPinnedNotices - 1);
    final toDemoteIds = pinnedList
        .take(overflowCount)
        .map((p) => p.postId)
        .toSet();

    for (int i = 0; i < list.length; i++) {
      if (toDemoteIds.contains(list[i].postId)) {
        list[i] = list[i].copyWith(noticeType: BoardNoticeType.board);
      }
    }
  }

  Future<List<BoardPostModel>> fetchPosts(
    int clubId, {
    String? clubName,
  }) async {
    _ensureClubSeeded(clubId, clubName: clubName);
    final list = List<BoardPostModel>.from(_postsByClub[clubId] ?? const []);
    list.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      final timeCmp = b.createdAt.compareTo(a.createdAt);
      if (timeCmp != 0) return timeCmp;
      return b.postId.compareTo(a.postId);
    });
    return list;
  }

  /// 현재 등록된 필독 공지 목록 조회 (최대 2개)
  List<BoardPostModel> getPinnedPosts(int clubId) {
    final list = _postsByClub[clubId] ?? const [];
    final pinned = list.where((p) => p.isPinned).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return pinned;
  }

  Future<BoardPostModel> fetchPostDetail(int clubId, int postId) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;
    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }
    final updated = list[index].copyWith(viewCount: list[index].viewCount + 1);
    list[index] = updated;
    return updated;
  }

  Future<BoardPostModel> togglePostLike(int clubId, int postId) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;
    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }
    final current = list[index];
    final nextLiked = !current.isLiked;
    final nextCount = nextLiked
        ? current.likeCount + 1
        : (current.likeCount > 0 ? current.likeCount - 1 : 0);

    final updated = current.copyWith(isLiked: nextLiked, likeCount: nextCount);
    list[index] = updated;
    return updated;
  }

  Future<BoardPostModel> updatePostNoticeType(
    int clubId,
    int postId,
    BoardNoticeType noticeType,
  ) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;

    if (noticeType == BoardNoticeType.pinned) {
      _enforcePinnedLimit(list, excludePostId: postId);
    }

    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }
    final updated = list[index].copyWith(noticeType: noticeType);
    list[index] = updated;
    return updated;
  }

  Future<BoardPostModel> createPost(
    CreatePostRequestDto dto, {
    required String authorName,
  }) async {
    _ensureClubSeeded(dto.clubId);
    final list = _postsByClub[dto.clubId]!;

    if (dto.noticeType == BoardNoticeType.pinned) {
      _enforcePinnedLimit(list);
    }

    final created = BoardPostModel(
      postId: ++_nextPostId,
      clubId: dto.clubId,
      boardCategory: normalizeBoardName(dto.boardCategory),
      title: dto.title,
      content: dto.content,
      authorName: authorName,
      isAnonymous: dto.isAnonymous,
      createdAt: DateTime.now(),
      viewCount: 0,
      likeCount: 0,
      isLiked: false,
      noticeType: dto.noticeType,
      tags: List<String>.from(dto.tags),
      attachments: List<BoardAttachmentModel>.from(dto.attachments),
      comments: const [],
    );

    list.insert(0, created);
    return created;
  }

  Future<BoardPostModel> updatePost(
    int clubId,
    int postId,
    CreatePostRequestDto dto,
  ) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;

    if (dto.noticeType == BoardNoticeType.pinned) {
      _enforcePinnedLimit(list, excludePostId: postId);
    }

    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }

    final updated = list[index].copyWith(
      boardCategory: normalizeBoardName(dto.boardCategory),
      title: dto.title,
      content: dto.content,
      tags: List<String>.from(dto.tags),
      attachments: List<BoardAttachmentModel>.from(dto.attachments),
      noticeType: dto.noticeType,
      isAnonymous: dto.isAnonymous,
    );
    list[index] = updated;
    return updated;
  }

  Future<void> deletePost(int clubId, int postId) async {
    _ensureClubSeeded(clubId);
    _postsByClub[clubId]?.removeWhere((p) => p.postId == postId);
  }

  Future<BoardPostModel> addComment(
    int clubId,
    int postId, {
    required String authorName,
    required String content,
    bool isAnonymous = false,
    int? parentCommentId,
  }) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;
    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }

    final current = list[index];
    final newComment = BoardCommentModel(
      commentId: ++_nextCommentId,
      postId: postId,
      parentCommentId: parentCommentId,
      authorName: authorName,
      isAnonymous: isAnonymous,
      isPostAuthor: current.authorName == authorName,
      content: content,
      createdAt: DateTime.now(),
      likeCount: 0,
      isLiked: false,
      isDeleted: false,
    );

    final updated = current.copyWith(
      comments: [...current.comments, newComment],
    );
    list[index] = updated;
    return updated;
  }

  /// 답글이 달린 댓글 삭제 시 소프트 삭제(isDeleted: true)하여 답글 유지,
  /// 답글이 없는 댓글은 즉시 삭제
  Future<BoardPostModel> deleteComment(
    int clubId,
    int postId,
    int commentId,
  ) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;
    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }

    final current = list[index];
    final targetIndex = current.comments.indexWhere(
      (c) => c.commentId == commentId,
    );
    if (targetIndex == -1) return current;

    final target = current.comments[targetIndex];
    final hasActiveReplies = current.comments.any(
      (c) => c.parentCommentId == commentId && !c.isDeleted,
    );

    final List<BoardCommentModel> nextComments = List.from(current.comments);

    if (hasActiveReplies) {
      nextComments[targetIndex] = target.copyWith(
        isDeleted: true,
        content: '삭제된 댓글입니다.',
      );
    } else {
      nextComments.removeAt(targetIndex);
      // 삭제된 답글의 부모 댓글이 이미 소프트 삭제 상태이고 남은 답글이 없다면 부모도 정리
      if (target.parentCommentId != null) {
        final parentIndex = nextComments.indexWhere(
          (c) => c.commentId == target.parentCommentId,
        );
        if (parentIndex != -1 && nextComments[parentIndex].isDeleted) {
          final stillHasReplies = nextComments.any(
            (c) => c.parentCommentId == target.parentCommentId && !c.isDeleted,
          );
          if (!stillHasReplies) {
            nextComments.removeAt(parentIndex);
          }
        }
      }
    }

    final updated = current.copyWith(comments: nextComments);
    list[index] = updated;
    return updated;
  }

  Future<BoardPostModel> toggleCommentLike(
    int clubId,
    int postId,
    int commentId, {
    String? currentUserName,
  }) async {
    _ensureClubSeeded(clubId);
    final list = _postsByClub[clubId]!;
    final index = list.indexWhere((p) => p.postId == postId);
    if (index == -1) {
      throw StateError('게시글을 찾을 수 없습니다: $postId');
    }

    final current = list[index];
    final updatedComments = current.comments.map((c) {
      if (c.commentId != commentId || c.isDeleted) return c;
      final nextLiked = !c.isLiked;
      final nextCount = nextLiked
          ? c.likeCount + 1
          : (c.likeCount > 0 ? c.likeCount - 1 : 0);
      return c.copyWith(isLiked: nextLiked, likeCount: nextCount);
    }).toList();

    final updated = current.copyWith(comments: updatedComments);
    list[index] = updated;
    return updated;
  }

  // --- 임시저장 관리 ---

  List<BoardPostDraftModel> getDrafts(int clubId) {
    return List<BoardPostDraftModel>.from(_draftsByClub[clubId] ?? const []);
  }

  BoardPostDraftModel saveDraft({
    required int clubId,
    String? boardCategory,
    required String title,
    required String content,
    List<String> tags = const [],
    List<BoardAttachmentModel> attachments = const [],
    BoardNoticeType noticeType = BoardNoticeType.none,
    bool isAnonymous = false,
  }) {
    final draft = BoardPostDraftModel(
      draftId: ++_nextDraftId,
      clubId: clubId,
      boardCategory: boardCategory,
      title: title,
      content: content,
      tags: List<String>.from(tags),
      attachments: List<BoardAttachmentModel>.from(attachments),
      noticeType: noticeType,
      isAnonymous: isAnonymous,
      savedAt: DateTime.now(),
    );

    final list = _draftsByClub.putIfAbsent(clubId, () => []);
    list.insert(0, draft);
    return draft;
  }

  void deleteDraft(int clubId, int draftId) {
    _draftsByClub[clubId]?.removeWhere((d) => d.draftId == draftId);
  }

  // --- 즐겨찾기 게시판 및 사용자 활동 조회 ---

  String _userBoardKey(int clubId, int userId) => '${clubId}_$userId';

  Set<String> getFavoriteBoards(int clubId, {required int userId}) {
    return Set<String>.from(
      _favoriteBoardsByUser[_userBoardKey(clubId, userId)] ?? <String>{},
    );
  }

  Future<Set<String>> toggleFavoriteBoard(
    int clubId,
    String boardName, {
    required int userId,
  }) async {
    final key = _userBoardKey(clubId, userId);
    final current = _favoriteBoardsByUser.putIfAbsent(key, () => <String>{});
    if (current.contains(boardName)) {
      current.remove(boardName);
    } else {
      current.add(boardName);
    }
    return Set<String>.from(current);
  }

  Future<UserBoardActivityData> fetchUserBoardActivity(
    int clubId, {
    required String userNickname,
  }) async {
    final allPosts = await fetchPosts(clubId);

    final writtenPosts = allPosts
        .where((post) => post.authorName == userNickname)
        .toList();

    final List<UserCommentActivityItem> writtenComments = [];
    final List<BoardPostModel> commentedPosts = [];
    final Set<int> commentedPostIds = {};

    for (final post in allPosts) {
      final myCommentsInPost = post.comments
          .where((c) => !c.isDeleted && c.authorName == userNickname)
          .toList();

      if (myCommentsInPost.isNotEmpty &&
          !commentedPostIds.contains(post.postId)) {
        commentedPostIds.add(post.postId);
        commentedPosts.add(post);
      }

      for (final comment in myCommentsInPost) {
        writtenComments.add(
          UserCommentActivityItem(post: post, comment: comment),
        );
      }
    }

    final likedPosts = allPosts.where((post) => post.isLiked).toList();

    return UserBoardActivityData(
      writtenPosts: writtenPosts,
      writtenComments: writtenComments,
      commentedPosts: commentedPosts,
      likedPosts: likedPosts,
    );
  }
}
