import 'package:flutter/foundation.dart';

import '../models/club_models.dart';
import '../screens/common/my_clubs_screen.dart';
import 'api_client.dart';
import 'notification_settings_store.dart';

typedef ClubList = List<ClubModel>;
typedef BoardSummaryList = List<BoardSummaryModel>;

/// 동아리 / 내 동아리 / 지원서 데이터 (백엔드 API 연결)
///
/// - 동아리 목록·상세는 서버에서 받아 [_clubCache]에 저장해 두고, 화면에서 바로 꺼내 쓸 수 있게 함
/// - 내 동아리 목록은 예전 화면 코드와 맞추려고 [MyClubsScreen.joinedClubs]에 채워 넣음
class ClubRepository extends ChangeNotifier {
  ClubRepository._();
  static final ClubRepository instance = ClubRepository._();

  final ApiClient _api = ApiClient.instance;
  final Map<int, ClubModel> _clubCache = {};
  List<UserClubApplicationStatusModel> _myStatuses = [];

  /// 로그인 직후 / 앱 시작 시 한 번 불러오기
  Future<void> bootstrap() async {
    await Future.wait([
      fetchClubs().then((_) {}).catchError((_) {}),
      refreshJoinedClubs().catchError((_) {}),
      fetchMyApplicationStatuses().then((_) {}).catchError((_) {}),
      // 알림 설정도 미리 받아 둠 (설정 화면을 열자마자 내 설정이 보이게)
      NotificationSettingsStore.load().then((_) {}).catchError((_) {}),
    ]);
  }

  /// 로그아웃 시 내 데이터 비우기
  void clear() {
    NotificationSettingsStore.clear();
    MyClubsScreen.joinedClubs.clear();
    MyClubsScreen.clubsNotifier.notify();
    _myStatuses = [];
    notifyListeners();
  }

  // ───────── 내 동아리 ─────────

  Set<int> get joinedClubIds {
    return MyClubsScreen.joinedClubs
        .map((club) => club['clubId'] as int? ?? 0)
        .where((id) => id != 0)
        .toSet();
  }

  bool isClubJoined(int clubId) => joinedClubIds.contains(clubId);

  /// 내가 회장인 동아리인지
  bool isPresidentOf(int clubId) {
    return MyClubsScreen.joinedClubs.any(
      (c) => c['clubId'] == clubId && c['isPresident'] == true,
    );
  }

  /// GET /api/clubs/me/joined → MyClubsScreen.joinedClubs 채우기
  Future<void> refreshJoinedClubs() async {
    final list = asJsonList(await _api.get('/api/clubs/me/joined'));
    MyClubsScreen.joinedClubs
      ..clear()
      ..addAll(list);
    MyClubsScreen.clubsNotifier.notify();
    notifyListeners();
  }

  // ───────── 동아리 ─────────

  ClubModel? getCachedClub(int clubId) => _clubCache[clubId];

  ClubModel? findClubByName(String clubName) {
    final normalized = clubName.trim().toLowerCase();
    for (final club in _clubCache.values) {
      if (club.clubName.trim().toLowerCase() == normalized) return club;
    }
    return null;
  }

  /// GET /api/clubs
  Future<ClubList> fetchClubs() async {
    final list = asJsonList(
      await _api.get('/api/clubs'),
    ).map(ClubModel.fromJson).toList();
    for (final c in list) {
      // 목록에는 새 소식 사진이 없으니 상세에서 받은 값은 유지
      final old = _clubCache[c.clubId];
      _clubCache[c.clubId] = old == null
          ? c
          : c.copyWith(newsImages: old.newsImages);
    }
    notifyListeners();
    return list;
  }

  /// GET /api/clubs/:clubId (조회수 +1)
  Future<ClubModel> fetchClubDetail(int clubId) async {
    final club = ClubModel.fromJson(
      asJsonMap(await _api.get('/api/clubs/$clubId')),
    );
    _clubCache[clubId] = club;
    notifyListeners();
    return club;
  }

  /// PATCH /api/clubs/:clubId + PUT /api/clubs/:clubId/faqs (회장)
  Future<ClubModel> updateClubDetail(ClubModel updatedClub) async {
    final id = updatedClub.clubId;
    await _api.patch(
      '/api/clubs/$id',
      body: {
        'name': updatedClub.clubName,
        'description': updatedClub.description,
        'logoUrl': updatedClub.logoUrl,
        'bannerUrl': updatedClub.bannerUrl,
        'meetingTime': updatedClub.meetingTime,
        'location': updatedClub.location,
        'isRecruiting': updatedClub.isRecruiting,
        'activities': updatedClub.activities,
      },
    );
    await _api.put(
      '/api/clubs/$id/faqs',
      body: {
        'faqs': updatedClub.faqs
            .map((f) => {'question': f.question, 'answer': f.answer})
            .toList(),
      },
    );
    final saved = await fetchClubDetail(id);

    // 내 동아리 목록의 이름/소개도 같이 맞춤
    for (final c in MyClubsScreen.joinedClubs) {
      if (c['clubId'] == id) {
        c['clubName'] = saved.clubName;
        c['description'] = saved.description;
        c['meetingTime'] = saved.meetingTime;
        c['location'] = saved.location;
        c['isRecruiting'] = saved.isRecruiting;
        c['logo'] = saved.logoUrl;
      }
    }
    MyClubsScreen.clubsNotifier.notify();
    return saved;
  }

  // ───────── 지원서 ─────────

  /// POST /api/clubs/:clubId/applications
  Future<ClubApplicationModel> submitClubApplication(
    ClubApplicationModel application,
  ) async {
    final data = asJsonMap(
      await _api.post(
        '/api/clubs/${application.clubId}/applications',
        body: {
          'motive': application.motive,
          'interests': application.interests,
          'tools': application.tools,
          'experience': application.experience,
          'preparation': application.preparation,
        },
      ),
    );
    final created = ClubApplicationModel(
      applicationId: data['applicationId'] as int? ?? 0,
      clubId: application.clubId,
      userId: application.userId,
      studentId: application.studentId,
      applicantName: application.applicantName,
      department: application.department,
      grade: application.grade,
      appliedAt: DateTime.now(),
      status: JoinApplicationStatus.pending,
      motive: application.motive,
      interests: application.interests,
      tools: application.tools,
      experience: application.experience,
      preparation: application.preparation,
    );
    await fetchMyApplicationStatuses();
    return created;
  }

  /// GET /api/clubs/:clubId/applications (회장) — 대기 중 먼저, 처리 완료는 최근 처리 순
  Future<List<ClubApplicationModel>> fetchClubApplications(int clubId) async {
    final raw = asJsonList(await _api.get('/api/clubs/$clubId/applications'))
        .where((a) => a['status'] != 'CANCELED')
        .map((a) => _applicationFromApi(clubId, a))
        .toList();

    final pending =
        raw.where((a) => a.status == JoinApplicationStatus.pending).toList()
          ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    final processed =
        raw.where((a) => a.status != JoinApplicationStatus.pending).toList()
          ..sort((a, b) {
            final aTime = a.processedAt ?? a.appliedAt;
            final bTime = b.processedAt ?? b.appliedAt;
            return bTime.compareTo(aTime);
          });
    return [...pending, ...processed];
  }

  /// PATCH /api/applications/:id/status (회장) — 승인하면 서버에서 자동으로 동아리 회원이 됨
  Future<ClubApplicationModel> decideClubApplication({
    required int clubId,
    required int applicationId,
    required bool approve,
  }) async {
    await _api.patch(
      '/api/applications/$applicationId/status',
      body: {'status': approve ? 'ACCEPTED' : 'REJECTED'},
    );
    final list = await fetchClubApplications(clubId);
    if (approve) {
      try {
        await fetchClubDetail(clubId); // 회원 수 갱신
      } on ApiException catch (_) {
        // 회원 수 갱신 실패는 무시
      }
    }
    notifyListeners();
    return list.firstWhere(
      (a) => a.applicationId == applicationId,
      orElse: () => throw const ApiException(404, '해당 가입 신청 내역을 찾을 수 없습니다.'),
    );
  }

  /// GET /api/applications/me — 진행 중(isActive) + 지난 이력
  Future<List<UserClubApplicationStatusModel>>
  fetchMyApplicationStatuses() async {
    final data = asJsonMap(await _api.get('/api/applications/me'));
    final active = asJsonList(data['inProgress']).map(
      (a) => UserClubApplicationStatusModel.fromJson({
        'application_id': a['applicationId'],
        'club_id': a['clubId'],
        'club_name': a['clubName'],
        'category': a['category'] ?? '',
        'logo_url': a['logo'] ?? '',
        'is_active': true,
        'status_text': a['statusText'] ?? '',
        'steps': a['steps'] ?? const [],
        'current_step': a['currentStep'] ?? 0,
        // 동아리가 따로 남긴 안내가 없으면 단계에 맞는 기본 안내 문구
        'notice_title': _filled(a['noticeTitle']) ?? _defaultNotice(a['status']).$1,
        'notice_detail':
            _filled(a['noticeDetail']) ?? _defaultNotice(a['status']).$2,
        'applied_date': a['appliedDate'] ?? '',
      }),
    );
    final past = asJsonList(data['history']).map(
      (a) => UserClubApplicationStatusModel.fromJson({
        'application_id': a['applicationId'],
        'club_id': a['clubId'],
        'club_name': a['clubName'],
        'category': a['category'] ?? '',
        'logo_url': a['logo'] ?? '',
        'is_active': false,
        'result': a['result'] ?? '',
        'applied_date': a['appliedDate'] ?? '',
      }),
    );
    _myStatuses = [...active, ...past];
    notifyListeners();
    return List.of(_myStatuses);
  }

  static String? _filled(dynamic v) {
    final text = v?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// 지원 단계별 기본 안내 (제목, 설명)
  static (String, String) _defaultNotice(dynamic status) {
    return switch (status?.toString()) {
      'INTERVIEW' => (
        '면접을 기다리고 있어요',
        '서류 심사를 통과했어요! 면접 일정은 동아리에서 따로 안내해 드려요.',
      ),
      'ACCEPTED' => (
        '최종 합격되었어요! 축하합니다 🎉',
        '이제 동아리 회원이에요. 내 동아리에서 확인해 보세요.',
      ),
      'REJECTED' => (
        '아쉽지만 이번에는 함께하지 못하게 되었어요',
        '다음 모집 때 다시 도전해 주세요.',
      ),
      _ => (
        '서류 합격을 기다리고 있어요',
        '동아리에서 지원서를 검토하고 있어요. 결과가 나오면 알림으로 알려드릴게요.',
      ),
    };
  }

  /// 마지막으로 불러온 내 지원 현황 (마이 페이지 건수 표시용)
  List<UserClubApplicationStatusModel> get cachedMyStatuses =>
      List.unmodifiable(_myStatuses);

  ClubApplicationModel _applicationFromApi(
    int clubId,
    Map<String, dynamic> a,
  ) {
    final applicant = asJsonMap(a['applicant']);
    final answers = asJsonMap(a['answers']);
    final rawStatus = a['status']?.toString() ?? '';
    final status = switch (rawStatus) {
      'ACCEPTED' => 'APPROVED',
      'REJECTED' => 'REJECTED',
      _ => 'PENDING',
    };
    final stId = applicant['stId']?.toString() ?? '';
    return ClubApplicationModel.fromJson({
      'application_id': a['applicationId'],
      'club_id': a['clubId'] ?? clubId,
      'user_id': a['userId'] ?? 0,
      'student_id': stId,
      'applicant_name': applicant['name'] ?? '',
      'department': applicant['department'] ?? '',
      'grade': _gradeFromStudentId(stId),
      'applied_at': a['appliedAt'],
      'status': status,
      'processed_at': a['processedAt'],
      'motive': answers['motive'] ?? '',
      'interests': answers['interests'] ?? const [],
      'tools': answers['tools'] ?? '',
      'experience': answers['experience'] ?? '',
      'preparation': answers['preparation'] ?? '',
    });
  }

  /// 학번 앞 4자리(입학 연도)로 학년 계산
  static String _gradeFromStudentId(String stId) {
    if (stId.length < 4) return '';
    final entry = int.tryParse(stId.substring(0, 4));
    if (entry == null || entry < 2000) return '';
    final now = DateTime.now();
    final schoolYear = now.month >= 3 ? now.year : now.year - 1;
    final grade = (schoolYear - entry + 1).clamp(1, 4);
    return '$grade학년';
  }

  // ───────── 게시판 탭 요약 ─────────

  /// GET /api/clubs/boards/summaries?scope=all
  Future<BoardSummaryList> fetchAllBoardSummaries() async {
    return asJsonList(
      await _api.get('/api/clubs/boards/summaries', query: {'scope': 'all'}),
    ).map(BoardSummaryModel.fromJson).toList();
  }

  /// GET /api/clubs/boards/summaries?scope=mine
  Future<BoardSummaryList> fetchMyBoardSummaries() async {
    return asJsonList(
      await _api.get('/api/clubs/boards/summaries', query: {'scope': 'mine'}),
    ).map(BoardSummaryModel.fromJson).toList();
  }
}
