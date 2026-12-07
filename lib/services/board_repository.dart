import '../models/board_post_models.dart';
import 'api_client.dart';
import 'user_session.dart';

/// 동아리 게시판 (백엔드 API 연결)
///
/// - 화면에서 바로 꺼내 쓰는 값(필독 공지, 임시저장, 즐겨찾기)은 서버에서 받은 뒤 메모리에 저장해 둠
/// - 임시저장은 화면 코드가 즉시 결과를 기대해서, 메모리에 먼저 넣고 서버 저장은 뒤에서 처리
class BoardRepository {
  BoardRepository._();

  static final BoardRepository instance = BoardRepository._();

  /// 필독 공지 최대 개수 제한 (게시판 공지는 무제한) — 서버도 같은 규칙
  static const int maxPinnedNotices = 2;

  /// 동아리 게시판 카테고리 표준 목록
  static const List<String> defaultBoardCategories = [
    '자유게시판',
    '정보 공유 게시판',
    '질문게시판',
    '홍보게시판',
  ];

  final ApiClient _api = ApiClient.instance;
  final Map<int, List<BoardPostModel>> _postsByClub = {};
  final Map<int, List<BoardPostDraftModel>> _draftsByClub = {};
  final Map<int, Set<String>> _favoritesByClub = {};
  int _tempDraftId = -1;

  /// 게시판명 정규화 (띄어쓰기/접미사 차이로 인한 누락 방지)
  static String normalizeBoardName(String name) {
    final trimmed = name.trim();
    if (trimmed == '정보공유' || trimmed == '정보공유게시판') {
      return '정보 공유 게시판';
    }
    return trimmed;
  }

  String _base(int clubId) => '/api/clubs/$clubId';

  BoardPostModel _parsePost(dynamic data) {
    final post = BoardPostModel.fromJson(asJsonMap(data));
    return post.copyWith(boardCategory: normalizeBoardName(post.boardCategory));
  }

  /// 받은 게시글로 메모리 목록 갱신
  BoardPostModel _remember(BoardPostModel post) {
    final list = _postsByClub.putIfAbsent(post.clubId, () => []);
    final idx = list.indexWhere((p) => p.postId == post.postId);
    if (idx == -1) {
      list.insert(0, post);
    } else {
      list[idx] = post;
    }
    return post;
  }

  // ───────── 게시글 ─────────

  /// GET /api/clubs/:clubId/posts — 필독 먼저, 최신순
  /// 처음 열 때 임시저장 글과 즐겨찾기도 같이 받아 둠
  Future<List<BoardPostModel>> fetchPosts(
    int clubId, {
    String? clubName,
  }) async {
    final list = asJsonList(
      await _api.get('${_base(clubId)}/posts'),
    ).map(_parsePost).toList();
    list.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      final timeCmp = b.createdAt.compareTo(a.createdAt);
      if (timeCmp != 0) return timeCmp;
      return b.postId.compareTo(a.postId);
    });
    _postsByClub[clubId] = List.of(list);

    if (UserSession.isAuthenticated) {
      await Future.wait([_loadDrafts(clubId), _loadFavorites(clubId)]);
    }
    return list;
  }

  /// 현재 등록된 필독 공지 목록 (최대 2개) — 마지막으로 받은 목록 기준
  List<BoardPostModel> getPinnedPosts(int clubId) {
    final list = _postsByClub[clubId] ?? const [];
    return list.where((p) => p.isPinned).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// GET /api/clubs/:clubId/posts/:postId (조회수 +1)
  Future<BoardPostModel> fetchPostDetail(int clubId, int postId) async {
    return _remember(
      _parsePost(await _api.get('${_base(clubId)}/posts/$postId')),
    );
  }

  /// POST /api/clubs/:clubId/posts/:postId/like
  Future<BoardPostModel> togglePostLike(int clubId, int postId) async {
    return _remember(
      _parsePost(await _api.post('${_base(clubId)}/posts/$postId/like')),
    );
  }

  /// PATCH /api/clubs/:clubId/posts/:postId/notice (회장)
  /// 필독이 2개를 넘으면 서버가 가장 오래된 필독을 게시판 공지로 바꿈 → 목록 다시 받기
  Future<BoardPostModel> updatePostNoticeType(
    int clubId,
    int postId,
    BoardNoticeType noticeType,
  ) async {
    final updated = _remember(
      _parsePost(
        await _api.patch(
          '${_base(clubId)}/posts/$postId/notice',
          body: {'noticeType': noticeType.name},
        ),
      ),
    );
    if (noticeType == BoardNoticeType.pinned) {
      try {
        await fetchPosts(clubId);
      } on ApiException catch (_) {
        // 목록 갱신 실패는 무시
      }
    }
    return updated;
  }

  /// POST /api/clubs/:clubId/posts
  Future<BoardPostModel> createPost(
    CreatePostRequestDto dto, {
    required String authorName,
  }) async {
    final created = _remember(
      _parsePost(
        await _api.post(
          '${_base(dto.clubId)}/posts',
          body: {
            'boardCategory': normalizeBoardName(dto.boardCategory),
            'title': dto.title,
            'content': dto.content,
            'tags': dto.tags,
            'attachments': dto.attachments.map((e) => e.toJson()).toList(),
            'noticeType': dto.noticeType.name,
            'isAnonymous': dto.isAnonymous,
          },
        ),
      ),
    );
    if (dto.noticeType == BoardNoticeType.pinned) {
      try {
        await fetchPosts(dto.clubId);
      } on ApiException catch (_) {
        // 목록 갱신 실패는 무시
      }
    }
    return created;
  }

  /// PATCH /api/clubs/:clubId/posts/:postId (작성자) + 공지 종류가 바뀌면 notice API
  Future<BoardPostModel> updatePost(
    int clubId,
    int postId,
    CreatePostRequestDto dto,
  ) async {
    final before = _findCached(clubId, postId);
    var updated = _remember(
      _parsePost(
        await _api.patch(
          '${_base(clubId)}/posts/$postId',
          body: {
            'boardCategory': normalizeBoardName(dto.boardCategory),
            'title': dto.title,
            'content': dto.content,
            'tags': dto.tags,
            'attachments': dto.attachments.map((e) => e.toJson()).toList(),
          },
        ),
      ),
    );
    if ((before?.noticeType ?? updated.noticeType) != dto.noticeType) {
      updated = await updatePostNoticeType(clubId, postId, dto.noticeType);
    }
    return updated;
  }

  /// DELETE /api/clubs/:clubId/posts/:postId (작성자 또는 회장)
  Future<void> deletePost(int clubId, int postId) async {
    await _api.delete('${_base(clubId)}/posts/$postId');
    _postsByClub[clubId]?.removeWhere((p) => p.postId == postId);
  }

  BoardPostModel? _findCached(int clubId, int postId) {
    for (final p in _postsByClub[clubId] ?? const <BoardPostModel>[]) {
      if (p.postId == postId) return p;
    }
    return null;
  }

  // ───────── 댓글 ─────────

  /// POST /api/clubs/:clubId/posts/:postId/comments — 답글은 parentCommentId
  Future<BoardPostModel> addComment(
    int clubId,
    int postId, {
    required String authorName,
    required String content,
    bool isAnonymous = false,
    int? parentCommentId,
  }) async {
    return _remember(
      _parsePost(
        await _api.post(
          '${_base(clubId)}/posts/$postId/comments',
          body: {
            'content': content,
            'isAnonymous': isAnonymous,
            if (parentCommentId != null) 'parentCommentId': parentCommentId,
          },
        ),
      ),
    );
  }

  /// DELETE .../comments/:commentId — 답글이 있으면 서버가 "삭제된 댓글입니다"로 남김
  Future<BoardPostModel> deleteComment(
    int clubId,
    int postId,
    int commentId,
  ) async {
    return _remember(
      _parsePost(
        await _api.delete('${_base(clubId)}/posts/$postId/comments/$commentId'),
      ),
    );
  }

  /// POST .../comments/:commentId/like
  Future<BoardPostModel> toggleCommentLike(
    int clubId,
    int postId,
    int commentId, {
    String? currentUserName,
  }) async {
    return _remember(
      _parsePost(
        await _api.post(
          '${_base(clubId)}/posts/$postId/comments/$commentId/like',
        ),
      ),
    );
  }

  // ───────── 임시저장 (내 것만) ─────────

  Future<void> _loadDrafts(int clubId) async {
    try {
      final list = asJsonList(await _api.get('${_base(clubId)}/post-drafts'));
      _draftsByClub[clubId] = list.map((d) {
        final attachments = (d['attachments'] as List<dynamic>? ?? const [])
            .map((e) => BoardAttachmentModel.fromJson(asJsonMap(e)))
            .toList();
        return BoardPostDraftModel(
          draftId: d['draftId'] as int? ?? 0,
          clubId: clubId,
          boardCategory: d['boardCategory']?.toString(),
          title: d['title']?.toString() ?? '',
          content: d['content']?.toString() ?? '',
          tags: (d['tags'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
          attachments: attachments,
          noticeType: d['isPinned'] == true
              ? BoardNoticeType.pinned
              : BoardNoticeType.none,
          savedAt:
              DateTime.tryParse(d['savedAtIso']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
        );
      }).toList();
    } on ApiException catch (_) {
      // 임시저장 불러오기 실패는 무시 (메모리에 있는 것 사용)
    }
  }

  List<BoardPostDraftModel> getDrafts(int clubId) {
    return List<BoardPostDraftModel>.from(_draftsByClub[clubId] ?? const []);
  }

  /// 메모리에 바로 저장하고, 서버(POST /post-drafts) 저장은 뒤에서 처리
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
      draftId: _tempDraftId--,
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

    _api
        .post(
          '${_base(clubId)}/post-drafts',
          body: {
            'boardCategory': boardCategory,
            'title': title,
            'content': content,
            'tags': tags,
            'attachments': attachments.map((e) => e.toJson()).toList(),
            'isPinned': noticeType == BoardNoticeType.pinned,
          },
        )
        .then((data) {
          // 임시 번호를 서버 번호로 바꿔 둠 (나중에 삭제할 때 필요)
          final serverId = asJsonMap(data)['draftId'] as int?;
          final idx = list.indexWhere((d) => d.draftId == draft.draftId);
          if (serverId != null && idx != -1) {
            list[idx] = BoardPostDraftModel(
              draftId: serverId,
              clubId: draft.clubId,
              boardCategory: draft.boardCategory,
              title: draft.title,
              content: draft.content,
              tags: draft.tags,
              attachments: draft.attachments,
              noticeType: draft.noticeType,
              isAnonymous: draft.isAnonymous,
              savedAt: draft.savedAt,
            );
          }
        })
        .catchError((_) {});
    return draft;
  }

  void deleteDraft(int clubId, int draftId) {
    _draftsByClub[clubId]?.removeWhere((d) => d.draftId == draftId);
    if (draftId > 0) {
      _api
          .delete('${_base(clubId)}/post-drafts/$draftId')
          .then((_) {})
          .catchError((_) {});
    }
  }

  // ───────── 즐겨찾기 게시판 ─────────

  Future<void> _loadFavorites(int clubId) async {
    try {
      final data = asJsonMap(await _api.get('${_base(clubId)}/board-favorites'));
      _favoritesByClub[clubId] = (data['favorites'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toSet();
    } on ApiException catch (_) {
      // 실패하면 비어 있는 것으로
    }
  }

  /// 마지막으로 받은 즐겨찾기 (게시판 목록을 열 때 서버에서 받아 둠)
  Set<String> getFavoriteBoards(int clubId, {required int userId}) {
    return Set<String>.from(_favoritesByClub[clubId] ?? <String>{});
  }

  /// POST /api/clubs/:clubId/board-favorites/toggle
  Future<Set<String>> toggleFavoriteBoard(
    int clubId,
    String boardName, {
    required int userId,
  }) async {
    final data = asJsonMap(
      await _api.post(
        '${_base(clubId)}/board-favorites/toggle',
        body: {'boardName': boardName},
      ),
    );
    final favorites = (data['favorites'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toSet();
    _favoritesByClub[clubId] = favorites;
    return Set<String>.from(favorites);
  }

  // ───────── 내 활동 ─────────

  /// GET /api/clubs/:clubId/users/:userId/board-activity
  /// userId 를 안 주면 로그인한 내 활동, 주면 그 사람의 활동 (익명 글·댓글은 서버가 빼고 보냄)
  Future<UserBoardActivityData> fetchUserBoardActivity(
    int clubId, {
    required String userNickname,
    int? userId,
  }) async {
    final data = asJsonMap(
      await _api.get(
        '${_base(clubId)}/users/${userId ?? UserSession.currentUserId}/board-activity',
      ),
    );
    final user = asJsonMap(data['user']);
    List<BoardPostModel> posts(String key) =>
        asJsonList(data[key]).map(_parsePost).toList();

    return UserBoardActivityData(
      writtenPosts: posts('writtenPosts'),
      writtenComments: asJsonList(data['writtenComments'])
          .where((e) => e['post'] != null)
          .map(
            (e) => UserCommentActivityItem(
              post: _parsePost(e['post']),
              comment: BoardCommentModel.fromJson(asJsonMap(e['comment'])),
            ),
          )
          .toList(),
      commentedPosts: posts('commentedPosts'),
      likedPosts: posts('likedPosts'),
      userName: user['name']?.toString() ?? '',
      department: user['department']?.toString() ?? '',
      isMe: user['is_me'] as bool? ?? userId == null,
    );
  }
}
