import 'package:flutter/foundation.dart';

import '../models/club_fee_models.dart';
import 'api_client.dart';

/// 회비 관리 (백엔드 API 연결, 회장 전용)
/// 서버는 그 달 회원 중 기록이 없는 사람을 자동으로 "미납"으로 만들어서 돌려줌
class ClubFeeRepository extends ChangeNotifier {
  ClubFeeRepository._();
  static final ClubFeeRepository instance = ClubFeeRepository._();

  final ApiClient _api = ApiClient.instance;

  /// GET /api/clubs/{clubId}/fees?year={year}&month={month}
  Future<List<ClubFeeRecordModel>> fetchFeeRecords({
    required int clubId,
    required int year,
    required int month,
  }) async {
    return asJsonList(
      await _api.get(
        '/api/clubs/$clubId/fees',
        query: {'year': '$year', 'month': '$month'},
      ),
    ).map(ClubFeeRecordModel.fromJson).toList();
  }

  /// PATCH /api/clubs/{clubId}/fees/{feeId}
  /// Body: { "is_paid": isPaid }
  Future<ClubFeeRecordModel> updateSingleFeeStatus({
    required int clubId,
    required int feeId,
    required bool isPaid,
  }) async {
    final updated = ClubFeeRecordModel.fromJson(
      asJsonMap(
        await _api.patch(
          '/api/clubs/$clubId/fees/$feeId',
          body: {'is_paid': isPaid},
        ),
      ),
    );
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
    final list = asJsonList(
      await _api.patch(
        '/api/clubs/$clubId/fees/batch',
        body: {'fee_ids': feeIds, 'is_paid': isPaid},
      ),
    ).map(ClubFeeRecordModel.fromJson).toList();
    notifyListeners();
    return list;
  }

  /// POST /api/clubs/{clubId}/fees/remind
  /// Body: { "year": year, "month": month }  → 알림을 보낸 미납 부원 수
  Future<int> sendUnpaidReminder({
    required int clubId,
    required int year,
    required int month,
  }) async {
    final data = asJsonMap(
      await _api.post(
        '/api/clubs/$clubId/fees/remind',
        body: {'year': year, 'month': month},
      ),
    );
    return data['sent_count'] as int? ?? 0;
  }
}
