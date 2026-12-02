import '../screens/common/club_news_screen.dart';
import '../screens/common/club_news_write_screen.dart';
import 'api_client.dart';
import 'club_repository.dart';

/// 동아리 소식 (백엔드 API 연결)
///
/// 화면 코드는 예전처럼 [ClubNewsScreen.savedNewsList], [ClubNewsWriteScreen.draftPosts]를 읽고,
/// 이 저장소가 서버에서 받은 값으로 그 목록을 채우고 / 바뀐 내용을 서버에 저장함.
class NewsRepository {
  NewsRepository._();
  static final NewsRepository instance = NewsRepository._();

  final ApiClient _api = ApiClient.instance;

  int? clubIdOf(String clubName, {int? clubId}) =>
      clubId ?? ClubRepository.instance.findClubByName(clubName)?.clubId;

  String _base(int clubId) => '/api/clubs/$clubId';

  /// 서버 응답 → 화면에서 쓰는 Map (clubName은 화면이 넘겨준 이름으로 맞춤)
  Map<String, dynamic> _toPost(dynamic data, String clubName) {
    final m = asJsonMap(data);
    m['clubName'] = clubName;
    final images = m['image'];
    if (images is! List || images.isEmpty) m['image'] = <String>[];
    m['comments'] = (m['comments'] as List?) ?? [];
    return m;
  }

  /// 소식 목록 + (회장이면) 내 임시보관함을 서버에서 받아 화면 목록을 채움
  Future<void> loadClub(String clubName, {int? clubId}) async {
    final id = clubIdOf(clubName, clubId: clubId);
    if (id == null) return;

    final list = asJsonList(
      await _api.get('${_base(id)}/news'),
    ).map((e) => _toPost(e, clubName)).toList();
    ClubNewsScreen.savedNewsList
      ..removeWhere((p) => p['clubName'] == clubName)
      ..addAll(list);

    if (ClubRepository.instance.isPresidentOf(id)) {
      try {
        final drafts = asJsonList(await _api.get('${_base(id)}/news-drafts'));
        ClubNewsWriteScreen.draftPosts
          ..removeWhere((d) => d['clubName'] == clubName)
          ..addAll(
            drafts.map(
              (d) => {
                'id': 'srv_${d['draftId']}',
                'draftId': d['draftId'],
                'clubName': clubName,
                'date': d['date'] ?? '',
                'images': (d['images'] as List?) ?? [],
                'content': d['content'] ?? '',
              },
            ),
          );
      } on ApiException catch (_) {
        // 임시보관함을 못 받아도 소식 목록은 보여줌
      }
    }
  }

  /// POST /news — 소식 올리기 (사진은 /api/uploads 로 올린 주소)
  Future<Map<String, dynamic>> create(
    String clubName, {
    required List<String> images,
    required String content,
  }) async {
    final id = clubIdOf(clubName);
    if (id == null) throw const ApiException(404, '동아리 정보를 찾지 못했어요.');
    final post = _toPost(
      await _api.post(
        '${_base(id)}/news',
        body: {'content': content, 'images': images},
      ),
      clubName,
    );
    return post;
  }

  void _apply(Map post, Map<String, dynamic> fresh) {
    post
      ..['likes'] = fresh['likes']
      ..['isLiked'] = fresh['isLiked']
      ..['isPinned'] = fresh['isPinned']
      ..['comments'] = fresh['comments'];
  }

  /// POST /news/:id/like
  Future<void> toggleLike(Map post) async {
    final id = clubIdOf(post['clubName'].toString(), clubId: post['clubId'] as int?);
    final newsId = post['newsId'];
    if (id == null || newsId == null) return;
    _apply(
      post,
      _toPost(
        await _api.post('${_base(id)}/news/$newsId/like'),
        post['clubName'].toString(),
      ),
    );
  }

  /// POST /news/:id/pin — 메인 고정 토글 (서버가 다른 고정은 해제) → 목록 다시 받기
  Future<void> togglePin(String clubName, Map post) async {
    final id = clubIdOf(clubName, clubId: post['clubId'] as int?);
    final newsId = post['newsId'];
    if (id == null || newsId == null) return;
    await _api.post('${_base(id)}/news/$newsId/pin');
    await loadClub(clubName, clubId: id);
  }

  /// DELETE /news/:id
  Future<void> delete(String clubName, Map post) async {
    final id = clubIdOf(clubName, clubId: post['clubId'] as int?);
    final newsId = post['newsId'];
    if (id != null && newsId != null) {
      await _api.delete('${_base(id)}/news/$newsId');
    }
    ClubNewsScreen.savedNewsList.remove(post);
  }

  // ───────── 댓글 (반환: 서버 기준 최신 댓글 목록) ─────────

  Future<List> addComment(
    Map post, {
    required String content,
    bool isAnonymous = false,
    int? parentCommentId,
  }) async {
    final id = clubIdOf(post['clubName'].toString(), clubId: post['clubId'] as int?);
    final fresh = _toPost(
      await _api.post(
        '${_base(id!)}/news/${post['newsId']}/comments',
        body: {
          'text': content,
          'isAnonymous': isAnonymous,
          if (parentCommentId != null) 'parentCommentId': parentCommentId,
        },
      ),
      post['clubName'].toString(),
    );
    _apply(post, fresh);
    return fresh['comments'] as List;
  }

  Future<List> deleteComment(Map post, int commentId) async {
    final id = clubIdOf(post['clubName'].toString(), clubId: post['clubId'] as int?);
    final fresh = _toPost(
      await _api.delete(
        '${_base(id!)}/news/${post['newsId']}/comments/$commentId',
      ),
      post['clubName'].toString(),
    );
    _apply(post, fresh);
    return fresh['comments'] as List;
  }

  Future<List> likeComment(Map post, int commentId) async {
    final id = clubIdOf(post['clubName'].toString(), clubId: post['clubId'] as int?);
    final fresh = _toPost(
      await _api.post(
        '${_base(id!)}/news/${post['newsId']}/comments/$commentId/like',
      ),
      post['clubName'].toString(),
    );
    _apply(post, fresh);
    return fresh['comments'] as List;
  }

  // ───────── 임시보관함 ─────────

  /// 화면 목록에 먼저 넣고, 서버 저장은 뒤에서 (끝나면 서버 번호를 붙여 둠)
  void saveDraft(
    String clubName, {
    required List images,
    required String content,
    required String date,
  }) {
    final draft = <String, dynamic>{
      'id': 'news_draft_${DateTime.now().microsecondsSinceEpoch}',
      'clubName': clubName,
      'date': date,
      'images': List.from(images),
      'content': content,
    };
    ClubNewsWriteScreen.draftPosts.insert(0, draft);

    final id = clubIdOf(clubName);
    if (id == null) return;
    _api
        .post(
          '${_base(id)}/news-drafts',
          body: {
            'content': content,
            'images': images.map((e) => e.toString()).toList(),
          },
        )
        .then((data) {
          final serverId = asJsonMap(data)['draftId'];
          if (serverId != null) draft['draftId'] = serverId;
        })
        .catchError((_) {});
  }

  /// 화면 목록에서 빼고 서버에서도 삭제
  void deleteDraft(Map draft) {
    ClubNewsWriteScreen.draftPosts.remove(draft);
    final draftId = draft['draftId'];
    final id = clubIdOf(draft['clubName']?.toString() ?? '');
    if (draftId == null || id == null) return;
    _api
        .delete('${_base(id)}/news-drafts/$draftId')
        .then((_) {})
        .catchError((_) {});
  }
}
