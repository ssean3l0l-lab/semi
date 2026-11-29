import 'package:flutter/foundation.dart';

import '../models/club_fee_models.dart';

class ClubFeeRepository extends ChangeNotifier {
  ClubFeeRepository._();
  static final ClubFeeRepository instance = ClubFeeRepository._();

  static final List<ClubFeeRecordModel> _mockFeeRecords =
      _buildInitialMockRecords();

  /// GET /api/clubs/{clubId}/fees?year={year}&month={month}
  Future<List<ClubFeeRecordModel>> fetchFeeRecords({
    required int clubId,
    required int year,
    required int month,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    return _mockFeeRecords
        .where((r) => r.clubId == clubId && r.year == year && r.month == month)
        .toList();
  }

  /// PATCH /api/clubs/{clubId}/fees/{feeId}
  /// Body: { "is_paid": isPaid }
  Future<ClubFeeRecordModel> updateSingleFeeStatus({
    required int clubId,
    required int feeId,
    required bool isPaid,
  }) async {
    await Future.delayed(const Duration(milliseconds: 120));
    final idx = _mockFeeRecords.indexWhere(
      (r) => r.clubId == clubId && r.feeId == feeId,
    );
    if (idx == -1) {
      throw StateError('해당 회비 납부 내역을 찾을 수 없습니다.');
    }

    final updated = _mockFeeRecords[idx].copyWith(
      isPaid: isPaid,
      paidAt: isPaid ? DateTime.now() : null,
      clearPaidAt: !isPaid,
    );
    _mockFeeRecords[idx] = updated;
    notifyListeners();
    return updated;
  }

  /// PATCH /api/clubs/{clubId}/fees/batch
  /// Body: { "fee_ids": feeIds, "is_paid": isPaid }
  Future<List<ClubFeeRecordModel>> updateBatchFeeStatus({
    required int clubId,
    required List<int> feeIds,
    required bool isPaid,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final idSet = feeIds.toSet();
    final now = DateTime.now();
    final List<ClubFeeRecordModel> updatedList = [];

    for (int i = 0; i < _mockFeeRecords.length; i++) {
      final item = _mockFeeRecords[i];
      if (item.clubId == clubId && idSet.contains(item.feeId)) {
        final updated = item.copyWith(
          isPaid: isPaid,
          paidAt: isPaid ? now : null,
          clearPaidAt: !isPaid,
        );
        _mockFeeRecords[i] = updated;
        updatedList.add(updated);
      }
    }

    notifyListeners();
    return updatedList;
  }

  /// POST /api/clubs/{clubId}/fees/remind
  /// Body: { "year": year, "month": month, "target_user_ids": unpaidUserIds }
  Future<int> sendUnpaidReminder({
    required int clubId,
    required int year,
    required int month,
  }) async {
    await Future.delayed(const Duration(milliseconds: 180));
    final unpaidTargets = _mockFeeRecords.where(
      (r) =>
          r.clubId == clubId && r.year == year && r.month == month && !r.isPaid,
    );
    return unpaidTargets.length;
  }

  static List<ClubFeeRecordModel> _buildInitialMockRecords() {
    final List<ClubFeeRecordModel> records = [];

    // HelloWorld (clubId: 1) 부원 명단
    const List<_MemberSeed> helloWorldMembers = [
      _MemberSeed(
        userId: 2001,
        name: '정민준',
        studentId: '20241234',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2002,
        name: '정미영',
        studentId: '20242105',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2003,
        name: '김신아',
        studentId: '20242108',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2004,
        name: '손정민',
        studentId: '20242112',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2005,
        name: '김민준',
        studentId: '20241240',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2006,
        name: '최서연',
        studentId: '20251014',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2007,
        name: '강도윤',
        studentId: '20231509',
        joinYear: 2023,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2008,
        name: '윤하은',
        studentId: '20251033',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2009,
        name: '조현우',
        studentId: '20241821',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2010,
        name: '백지민',
        studentId: '20261102',
        joinYear: 2026,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2011,
        name: '이현수',
        studentId: '20231872',
        joinYear: 2023,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2012,
        name: '남민준',
        studentId: '20242119',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2013,
        name: '박민서',
        studentId: '20242124',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2014,
        name: '신호연',
        studentId: '20231880',
        joinYear: 2023,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2015,
        name: '김미영',
        studentId: '20242130',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2016,
        name: '이민호',
        studentId: '20242135',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2017,
        name: '황수빈',
        studentId: '20251087',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 2018,
        name: '문재현',
        studentId: '20261145',
        joinYear: 2026,
        joinMonth: 3,
      ),
    ];

    // 오프레임(Off-frame) (clubId: 9) 부원 명단
    const List<_MemberSeed> offframeMembers = [
      _MemberSeed(
        userId: 3101,
        name: '한지우',
        studentId: '2026118052',
        joinYear: 2026,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3102,
        name: '서예린',
        studentId: '2025114019',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3103,
        name: '박준혁',
        studentId: '2024112033',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3104,
        name: '김나연',
        studentId: '2024115087',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3105,
        name: '장우진',
        studentId: '2023119041',
        joinYear: 2023,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3106,
        name: '이하린',
        studentId: '2026118090',
        joinYear: 2026,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3107,
        name: '정다은',
        studentId: '2025113028',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3108,
        name: '최민재',
        studentId: '2024117064',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3109,
        name: '송유진',
        studentId: '2025116075',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3110,
        name: '오태양',
        studentId: '2023151018',
        joinYear: 2023,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3111,
        name: '강서윤',
        studentId: '2026118104',
        joinYear: 2026,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3112,
        name: '임지훈',
        studentId: '2024114092',
        joinYear: 2024,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3113,
        name: '노수민',
        studentId: '2025112061',
        joinYear: 2025,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3114,
        name: '신동현',
        studentId: '2023117083',
        joinYear: 2023,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3115,
        name: '유채원',
        studentId: '2026119015',
        joinYear: 2026,
        joinMonth: 3,
      ),
      _MemberSeed(
        userId: 3116,
        name: '배성민',
        studentId: '2024116039',
        joinYear: 2024,
        joinMonth: 3,
      ),
    ];

    void generateClubHistory({
      required int clubId,
      required List<_MemberSeed> members,
      required Set<int> novUnpaidUserIds,
    }) {
      // 2025년 1월 ~ 2026년 11월까지 월별 기록 생성
      for (final year in [2025, 2026]) {
        final maxMonth = (year == 2026) ? 11 : 12;
        for (int month = 1; month <= maxMonth; month++) {
          final activeMembers = members
              .where((m) => m.isActiveAt(year, month))
              .toList();

          for (int idx = 0; idx < activeMembers.length; idx++) {
            final member = activeMembers[idx];
            final bool isPaid;

            if (year == 2026 && month == 11) {
              // 2026년 11월 기준 납부/미납 구성
              isPaid = !novUnpaidUserIds.contains(member.userId);
            } else {
              // 11월 이전 기록: 월별로 납부/미납 여부가 자연스럽게 변동되도록 구성
              // - 성실 납부 부원(상위 일부)은 대부분 완납, 간헐적 미납 포함
              // - 나머지 부원은 월별 패턴에 따라 완납/미납 교차
              final hash = (member.userId * 7 + year * 13 + month * 5) % 10;
              if (idx < 4) {
                isPaid = hash != 0; // 약 90% 완납
              } else if (idx < activeMembers.length - 4) {
                isPaid = hash >= 3; // 약 70% 완납
              } else {
                isPaid = hash >= 6; // 약 40% 완납 (상습 미납군)
              }
            }

            final int feeId =
                clubId * 1000000 + (year - 2020) * 10000 + month * 100 + idx;

            records.add(
              ClubFeeRecordModel(
                feeId: feeId,
                clubId: clubId,
                userId: member.userId,
                memberName: member.name,
                studentId: member.studentId,
                year: year,
                month: month,
                isPaid: isPaid,
                paidAt: isPaid
                    ? DateTime(
                        year,
                        month,
                        2 + (idx % 7),
                        10 + (idx % 9),
                        (idx * 13) % 60,
                      )
                    : null,
              ),
            );
          }
        }
      }
    }

    // HelloWorld (clubId: 1) - 2026년 11월 완납 10명 / 미납 8명
    generateClubHistory(
      clubId: 1,
      members: helloWorldMembers,
      novUnpaidUserIds: const {2011, 2012, 2013, 2014, 2015, 2016, 2017, 2018},
    );

    // 오프레임(Off-frame) (clubId: 9) - 2026년 11월 완납 9명 / 미납 7명
    generateClubHistory(
      clubId: 9,
      members: offframeMembers,
      novUnpaidUserIds: const {3110, 3111, 3112, 3113, 3114, 3115, 3116},
    );

    return records;
  }
}

class _MemberSeed {
  final int userId;
  final String name;
  final String studentId;
  final int joinYear;
  final int joinMonth;

  const _MemberSeed({
    required this.userId,
    required this.name,
    required this.studentId,
    required this.joinYear,
    required this.joinMonth,
  });

  bool isActiveAt(int year, int month) {
    if (year > joinYear) return true;
    if (year == joinYear && month >= joinMonth) return true;
    return false;
  }
}
