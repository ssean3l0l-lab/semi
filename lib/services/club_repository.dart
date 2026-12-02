import 'package:flutter/foundation.dart';

import '../models/club_models.dart';
import '../screens/common/my_clubs_screen.dart';
import 'api_client.dart';
import 'notification_settings_store.dart';

typedef ClubList = List<ClubModel>;
typedef BoardSummaryList = List<BoardSummaryModel>;

/// 사용자 동아리 추천 설문 응답 모델
class ClubSurveyModel {
  final Set<String> interests; // Q1: 관심 분야
  final Set<String> goals; // Q2: 활동 목표
  final String? experienceLevel; // Q3: 경험 수준
  final Set<String> availableTimes; // Q4: 참여 가능 시간대
  final String? activityFrequency; // Q5: 희망 활동 빈도
  final DateTime submittedAt;

  const ClubSurveyModel({
    required this.interests,
    required this.goals,
    this.experienceLevel,
    required this.availableTimes,
    this.activityFrequency,
    required this.submittedAt,
  });
}

/// AI 맞춤 추천 결과 항목 (동아리 + 매칭 점수 + 추천 사유)
class ClubRecommendationItem {
  final ClubModel club;
  final int score;
  final String matchReason;
  final List<String> matchedKeywords;

  const ClubRecommendationItem({
    required this.club,
    required this.score,
    required this.matchReason,
    required this.matchedKeywords,
  });
}

class ClubRepository extends ChangeNotifier {
  ClubRepository._();
  static final ClubRepository instance = ClubRepository._();

  final ApiClient _api = ApiClient.instance;
  final Map<int, ClubModel> _clubCache = {};
  List<UserClubApplicationStatusModel> _myStatuses = [];

  ClubSurveyModel? _latestSurvey;
  bool _surveySkipped = false;

  ClubSurveyModel? get latestSurvey => _latestSurvey;
  bool get surveySkipped => _surveySkipped;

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
    _latestSurvey = null;
    _surveySkipped = false;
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

  /// 설문조사 저장 및 맞춤 동아리 추천 결과 갱신
  Future<List<ClubRecommendationItem>> submitSurvey(
    ClubSurveyModel survey,
  ) async {
    if (_clubCache.isEmpty) {
      await fetchClubs().catchError((_) => <ClubModel>[]);
    }
    _latestSurvey = survey;
    _surveySkipped = false;
    notifyListeners();
    return getRecommendedClubs();
  }

  /// 설문 '나중에' 선택 처리
  void skipSurvey() {
    _surveySkipped = true;
    notifyListeners();
  }

  /// 현재 설문 응답(없을 경우 기본 추천)을 기반으로 맞춤 동아리 목록 반환
  List<ClubRecommendationItem> getRecommendedClubs({int limit = 4}) {
    final allClubs = _clubCache.values.toList();
    if (allClubs.isEmpty) return const [];

    final survey = _latestSurvey;
    if (survey == null) {
      const defaultClubIds = [1, 7, 12, 5];
      final defaults = <ClubRecommendationItem>[];
      for (final id in defaultClubIds) {
        final club = getCachedClub(id);
        if (club != null) {
          defaults.add(
            ClubRecommendationItem(
              club: club,
              score: 50,
              matchReason: '신구대 인기 추천 동아리',
              matchedKeywords: [club.category],
            ),
          );
        }
      }
      if (defaults.isNotEmpty) {
        return defaults.take(limit).toList();
      }
      return allClubs
          .take(limit)
          .map(
            (club) => ClubRecommendationItem(
              club: club,
              score: 50,
              matchReason: '신구대 인기 추천 동아리',
              matchedKeywords: [club.category],
            ),
          )
          .toList();
    }

    final scoredItems = allClubs.map((club) {
      return _scoreClubForSurvey(club, survey);
    }).toList();

    scoredItems.sort((a, b) {
      final scoreDiff = b.score.compareTo(a.score);
      if (scoreDiff != 0) return scoreDiff;
      if (a.club.isRecruiting != b.club.isRecruiting) {
        return a.club.isRecruiting ? -1 : 1;
      }
      return a.club.clubId.compareTo(b.club.clubId);
    });

    final matched = scoredItems.where((item) => item.score > 0).toList();
    final finalList = matched.isNotEmpty ? matched : scoredItems;
    return finalList.take(limit).toList();
  }

  ClubRecommendationItem _scoreClubForSurvey(
    ClubModel club,
    ClubSurveyModel survey,
  ) {
    int score = 0;
    final matchedKeywords = <String>[];
    final searchableText =
        '${club.clubName} ${club.category} ${club.description} ${club.activities.join(' ')}'
            .toLowerCase();

    // 1. Q1: 관심 분야 매칭 (핵심 가중치)
    bool hasPrimaryInterestMatch = false;
    for (final interest in survey.interests) {
      switch (interest) {
        case '체육':
          if (club.category == '체육/스포츠') {
            score += 60;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('체육');
          }
          break;
        case '학술':
          if (club.category == '학술') {
            score += 55;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('학술');
          } else if (club.clubId == 8) {
            // 독서삼도(인문·독서 토론) 보조 가산점
            score += 25;
            matchedKeywords.add('학술');
          }
          break;
        case 'IT / 코딩':
          if (club.clubId == 1 ||
              searchableText.contains('프로그래밍') ||
              searchableText.contains('코딩') ||
              searchableText.contains('개발')) {
            score += 60;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('IT / 코딩');
          } else if (searchableText.contains('e스포츠')) {
            score += 32;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('IT / 코딩');
          }
          break;
        case '음악':
          if (club.clubId == 11 ||
              searchableText.contains('음악') ||
              searchableText.contains('악기') ||
              searchableText.contains('밴드')) {
            score += 60;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('음악');
          } else if (club.clubId == 7) {
            // 디포스(댄스·공연) 보조 가산점
            score += 35;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('음악');
          }
          break;
        case '문화 / 예술':
          if (club.category == '문화/예술') {
            score += 55;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('문화 / 예술');
          }
          break;
        case '사회 / 봉사':
          if (club.category == '사회/봉사') {
            score += 60;
            hasPrimaryInterestMatch = true;
            matchedKeywords.add('사회 / 봉사');
          }
          break;
      }
    }

    // 2. Q2: 활동 목표 매칭
    for (final goal in survey.goals) {
      switch (goal) {
        case '친구 사귀기':
          if ({3, 5, 6, 10, 12}.contains(club.clubId) ||
              searchableText.contains('친목') ||
              searchableText.contains('교류')) {
            score += 12;
          }
          break;
        case '취미 즐기기':
          if ({3, 4, 5, 6, 8, 9, 10, 11}.contains(club.clubId)) {
            score += 10;
          }
          break;
        case '함께 배우기':
          if ({1, 2, 8, 9}.contains(club.clubId) ||
              searchableText.contains('스터디') ||
              searchableText.contains('학습')) {
            score += 12;
          }
          break;
        case '프로젝트·대회':
          if ({1, 2, 4, 5, 6}.contains(club.clubId) ||
              searchableText.contains('대회') ||
              searchableText.contains('공모전') ||
              searchableText.contains('해커톤')) {
            score += 14;
          }
          break;
        case '공연·작품 만들기':
          if ({7, 9, 11}.contains(club.clubId) ||
              searchableText.contains('공연') ||
              searchableText.contains('사진전')) {
            score += 15;
          }
          break;
        case '봉사·나눔':
          if (club.category == '사회/봉사' || searchableText.contains('봉사')) {
            score += 18;
          }
          break;
      }
    }

    // 3. Q3: 경험 수준 매칭
    final exp = survey.experienceLevel ?? '';
    if (exp.startsWith('처음이에요')) {
      if ({1, 2, 3, 5, 6, 8, 9, 10, 12}.contains(club.clubId)) {
        score += 8;
      }
    } else if (exp.startsWith('익숙해요')) {
      if ({1, 2, 4, 5, 6, 7, 11}.contains(club.clubId)) {
        score += 8;
      }
    }

    // 4. Q4: 참여 가능 시간대 매칭
    final meeting = club.meetingTime;
    final isWeekendClub = meeting.contains('토요일') || meeting.contains('일요일');
    final isEveningClub =
        meeting.contains('17:') ||
        meeting.contains('18:') ||
        meeting.contains('19:') ||
        meeting.contains('20:');

    if (survey.availableTimes.contains('주말') && isWeekendClub) {
      score += 14;
      matchedKeywords.add('주말 활동');
    }
    if (survey.availableTimes.contains('평일 저녁') &&
        !isWeekendClub &&
        isEveningClub) {
      score += 12;
      matchedKeywords.add('평일 저녁');
    }
    if (survey.availableTimes.contains('평일 낮') &&
        !isWeekendClub &&
        !isEveningClub) {
      score += 12;
    }

    // 5. Q5: 희망 활동 빈도 매칭
    final freq = survey.activityFrequency ?? '';
    if (freq == '월 1~2회' && meeting.contains('격주')) {
      score += 12;
      matchedKeywords.add('월 1~2회');
    } else if (freq == '주 1회' &&
        meeting.contains('매주') &&
        !meeting.contains('·')) {
      score += 12;
      matchedKeywords.add('주 1회');
    } else if (freq == '주 2회 이상' && meeting.contains('·')) {
      score += 14;
      matchedKeywords.add('주 2회 이상');
    }

    // 현재 모집 중인 동아리 우대
    if (club.isRecruiting && hasPrimaryInterestMatch) {
      score += 5;
    }

    final uniqueKeywords = matchedKeywords.toSet().toList();
    final reason = uniqueKeywords.isNotEmpty
        ? '${uniqueKeywords.take(2).join(' · ')} 맞춤 추천'
        : '${club.category} 추천 동아리';

    return ClubRecommendationItem(
      club: club,
      score: score,
      matchReason: reason,
      matchedKeywords: uniqueKeywords,
    );
  }

  Future<ClubList> fetchClubs() async {
    final list = asJsonList(await _api.get('/api/clubs'))
        .map(ClubModel.fromJson)
        .toList();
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
        'notice_title':
            _filled(a['noticeTitle']) ?? _defaultNotice(a['status']).$1,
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
      'INTERVIEW' => ('면접을 기다리고 있어요', '서류 심사를 통과했어요! 면접 일정은 동아리에서 따로 안내해 드려요.'),
      'ACCEPTED' => ('최종 합격되었어요! 축하합니다 🎉', '이제 동아리 회원이에요. 내 동아리에서 확인해 보세요.'),
      'REJECTED' => ('아쉽지만 이번에는 함께하지 못하게 되었어요', '다음 모집 때 다시 도전해 주세요.'),
      _ => ('서류 합격을 기다리고 있어요', '동아리에서 지원서를 검토하고 있어요. 결과가 나오면 알림으로 알려드릴게요.'),
    };
  }

  /// 마지막으로 불러온 내 지원 현황 (마이 페이지 건수 표시용)
  List<UserClubApplicationStatusModel> get cachedMyStatuses =>
      List.unmodifiable(_myStatuses);

  ClubApplicationModel _applicationFromApi(int clubId, Map<String, dynamic> a) {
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
