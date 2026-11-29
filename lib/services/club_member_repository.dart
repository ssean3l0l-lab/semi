import 'package:flutter/foundation.dart';

import '../models/club_member_models.dart';
import '../screens/common/my_clubs_screen.dart';
import 'club_repository.dart';

class ClubMemberRepository extends ChangeNotifier {
  ClubMemberRepository._();
  static final ClubMemberRepository instance = ClubMemberRepository._();

  /// GET /api/clubs/{clubId}/members
  Future<List<ClubMemberModel>> fetchClubMembers(int clubId) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final list = _mockMembers.where((m) => m.clubId == clubId).toList()
      ..sort((a, b) => _rolePriority(a.role).compareTo(_rolePriority(b.role)));
    return list;
  }

  /// PATCH /api/clubs/{clubId}/members/{memberId}/role
  /// Body: { "role": newRole }
  Future<ClubMemberModel> updateMemberRole({
    required int clubId,
    required int memberId,
    required String newRole,
  }) async {
    await Future.delayed(const Duration(milliseconds: 140));
    final idx = _mockMembers.indexWhere(
      (m) => m.clubId == clubId && m.memberId == memberId,
    );
    if (idx == -1) {
      throw StateError('해당 동아리 부원을 찾을 수 없습니다.');
    }

    final updated = _mockMembers[idx].copyWith(role: newRole);
    _mockMembers[idx] = updated;
    notifyListeners();
    return updated;
  }

  /// POST /api/clubs/{clubId}/members/{newPresidentMemberId}/transfer-president
  /// 단일 DB 트랜잭션으로 기존 회장을 '부원'으로, 대상 부원을 '회장'으로 변경합니다.
  Future<void> transferPresidency({
    required int clubId,
    required int newPresidentMemberId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 180));
    final targetIdx = _mockMembers.indexWhere(
      (m) => m.clubId == clubId && m.memberId == newPresidentMemberId,
    );
    if (targetIdx == -1) {
      throw StateError('회장 권한을 위임할 부원을 찾을 수 없습니다.');
    }

    for (int i = 0; i < _mockMembers.length; i++) {
      final member = _mockMembers[i];
      if (member.clubId != clubId) continue;

      if (member.memberId == newPresidentMemberId) {
        _mockMembers[i] = member.copyWith(role: ClubRoleOptions.president);
      } else if (member.role == ClubRoleOptions.president) {
        _mockMembers[i] = member.copyWith(role: ClubRoleOptions.member);
      }
    }

    notifyListeners();
  }

  /// DELETE /api/clubs/{clubId}/members/{memberId}
  Future<void> kickMember({required int clubId, required int memberId}) async {
    await Future.delayed(const Duration(milliseconds: 140));
    final idx = _mockMembers.indexWhere(
      (m) => m.clubId == clubId && m.memberId == memberId,
    );
    if (idx == -1) {
      throw StateError('강퇴할 부원 정보를 찾을 수 없습니다.');
    }

    _mockMembers.removeAt(idx);
    await _syncClubMemberCount(clubId);
    notifyListeners();
  }

  Future<void> _syncClubMemberCount(int clubId) async {
    final cached = ClubRepository.instance.getCachedClub(clubId);
    if (cached != null && cached.memberCount > 0) {
      final nextCount = cached.memberCount - 1;
      await ClubRepository.instance.updateClubDetail(
        cached.copyWith(memberCount: nextCount),
      );
      final joinedIndex = MyClubsScreen.joinedClubs.indexWhere(
        (c) => c['clubId'] == clubId,
      );
      if (joinedIndex != -1) {
        MyClubsScreen.joinedClubs[joinedIndex]['memberCount'] = nextCount;
        MyClubsScreen.clubsNotifier.notify();
      }
    }
  }

  static int _rolePriority(String role) {
    switch (role) {
      case ClubRoleOptions.president:
        return 0;
      case ClubRoleOptions.vicePresident:
        return 1;
      case ClubRoleOptions.treasurer:
        return 2;
      case ClubRoleOptions.planningHead:
        return 3;
      case ClubRoleOptions.prHead:
        return 4;
      case ClubRoleOptions.managementHead:
        return 5;
      default:
        return 6;
    }
  }

  static final List<ClubMemberModel> _mockMembers = [
    // =========================================================================
    // clubId: 1 (HelloWorld) 부원 명단
    // =========================================================================
    ClubMemberModel(
      memberId: 101,
      clubId: 1,
      userId: 2001,
      name: '김민준',
      studentId: '20241234',
      department: 'IT소프트웨어과',
      grade: '3학년',
      role: ClubRoleOptions.president,
      isCurrentUser: true,
      joinedAt: DateTime(2024, 3, 4),
    ),
    ClubMemberModel(
      memberId: 102,
      clubId: 1,
      userId: 2002,
      name: '박하린',
      studentId: '20261108',
      department: '시각디자인과',
      grade: '1학년',
      role: ClubRoleOptions.vicePresident,
      joinedAt: DateTime(2026, 3, 5),
    ),
    ClubMemberModel(
      memberId: 103,
      clubId: 1,
      userId: 2003,
      name: '안혜지',
      studentId: '20251320',
      department: 'IT소프트웨어과',
      grade: '2학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2025, 3, 6),
    ),
    ClubMemberModel(
      memberId: 104,
      clubId: 1,
      userId: 2004,
      name: '최현중',
      studentId: '20261405',
      department: '시각디자인과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 6),
    ),
    ClubMemberModel(
      memberId: 105,
      clubId: 1,
      userId: 2005,
      name: '이도윤',
      studentId: '20261511',
      department: 'AI융합과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 7),
    ),
    ClubMemberModel(
      memberId: 106,
      clubId: 1,
      userId: 2006,
      name: '최 민',
      studentId: '20241622',
      department: '미디어콘텐츠과',
      grade: '3학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2024, 3, 8),
    ),
    ClubMemberModel(
      memberId: 107,
      clubId: 1,
      userId: 2007,
      name: '신민형',
      studentId: '20251348',
      department: 'IT소프트웨어과',
      grade: '2학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2025, 3, 9),
    ),
    ClubMemberModel(
      memberId: 108,
      clubId: 1,
      userId: 2008,
      name: '정대일',
      studentId: '20261419',
      department: '시각디자인과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 10),
    ),
    ClubMemberModel(
      memberId: 109,
      clubId: 1,
      userId: 2009,
      name: '정미영',
      studentId: '20242105',
      department: 'IT소프트웨어과',
      grade: '3학년',
      role: ClubRoleOptions.treasurer,
      joinedAt: DateTime(2024, 3, 5),
    ),
    ClubMemberModel(
      memberId: 110,
      clubId: 1,
      userId: 2010,
      name: '손정민',
      studentId: '20242112',
      department: 'AI융합과',
      grade: '3학년',
      role: ClubRoleOptions.planningHead,
      joinedAt: DateTime(2024, 3, 6),
    ),
    ClubMemberModel(
      memberId: 111,
      clubId: 1,
      userId: 2011,
      name: '윤하은',
      studentId: '20251033',
      department: '미디어콘텐츠과',
      grade: '2학년',
      role: ClubRoleOptions.prHead,
      joinedAt: DateTime(2025, 3, 7),
    ),
    ClubMemberModel(
      memberId: 112,
      clubId: 1,
      userId: 2012,
      name: '조현우',
      studentId: '20241821',
      department: 'IT소프트웨어과',
      grade: '3학년',
      role: ClubRoleOptions.managementHead,
      joinedAt: DateTime(2024, 3, 8),
    ),
    ClubMemberModel(
      memberId: 113,
      clubId: 1,
      userId: 2013,
      name: '백지민',
      studentId: '20261102',
      department: 'AI융합과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 11),
    ),
    ClubMemberModel(
      memberId: 114,
      clubId: 1,
      userId: 2014,
      name: '황수빈',
      studentId: '20251087',
      department: '시각디자인과',
      grade: '2학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2025, 3, 12),
    ),
    ClubMemberModel(
      memberId: 115,
      clubId: 1,
      userId: 2015,
      name: '문재현',
      studentId: '20261145',
      department: 'IT소프트웨어과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 12),
    ),
    ClubMemberModel(
      memberId: 116,
      clubId: 1,
      userId: 2016,
      name: '김신아',
      studentId: '20242108',
      department: '미디어콘텐츠과',
      grade: '3학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2024, 3, 14),
    ),

    // =========================================================================
    // clubId: 9 (오프레임(Off-frame)) 부원 명단
    // =========================================================================
    ClubMemberModel(
      memberId: 901,
      clubId: 9,
      userId: 3101,
      name: '한지우',
      studentId: '2024118052',
      department: '디지털디자인과',
      grade: '3학년',
      role: ClubRoleOptions.president,
      isCurrentUser: true,
      joinedAt: DateTime(2024, 3, 4),
    ),
    ClubMemberModel(
      memberId: 902,
      clubId: 9,
      userId: 3102,
      name: '서예린',
      studentId: '2025114019',
      department: '미디어콘텐츠과',
      grade: '2학년',
      role: ClubRoleOptions.vicePresident,
      joinedAt: DateTime(2025, 3, 5),
    ),
    ClubMemberModel(
      memberId: 903,
      clubId: 9,
      userId: 3103,
      name: '박준혁',
      studentId: '2024112033',
      department: '시각디자인과',
      grade: '3학년',
      role: ClubRoleOptions.treasurer,
      joinedAt: DateTime(2024, 3, 6),
    ),
    ClubMemberModel(
      memberId: 904,
      clubId: 9,
      userId: 3104,
      name: '김나연',
      studentId: '2025115087',
      department: '디지털디자인과',
      grade: '2학년',
      role: ClubRoleOptions.planningHead,
      joinedAt: DateTime(2025, 3, 7),
    ),
    ClubMemberModel(
      memberId: 905,
      clubId: 9,
      userId: 3105,
      name: '장우진',
      studentId: '2026119041',
      department: '미디어콘텐츠과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 8),
    ),
    ClubMemberModel(
      memberId: 906,
      clubId: 9,
      userId: 3106,
      name: '이하린',
      studentId: '2026118090',
      department: '시각디자인과',
      grade: '1학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2026, 3, 9),
    ),
    ClubMemberModel(
      memberId: 907,
      clubId: 9,
      userId: 3107,
      name: '정다은',
      studentId: '2025113028',
      department: 'IT소프트웨어과',
      grade: '2학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2025, 3, 10),
    ),
    ClubMemberModel(
      memberId: 908,
      clubId: 9,
      userId: 3108,
      name: '오태양',
      studentId: '2024151018',
      department: '미디어콘텐츠과',
      grade: '3학년',
      role: ClubRoleOptions.member,
      joinedAt: DateTime(2024, 3, 11),
    ),
  ];
}
