import 'package:flutter/foundation.dart';

import '../models/ledger_models.dart';
import 'api_client.dart';

/// 장부 관리 (백엔드 API 연결, 회장 전용)
/// 검색어는 서버에서 내용 부분 일치 + 초성 검색 + 금액으로 찾아 줌
class LedgerRepository extends ChangeNotifier {
  LedgerRepository._();
  static final LedgerRepository instance = LedgerRepository._();

  final ApiClient _api = ApiClient.instance;

  /// GET /api/clubs/{clubId}/ledgers?year={year}&month={month}&keyword={keyword}
  /// (isPresident 는 예전 화면 코드와 맞추려고 남겨 둔 값 — 권한은 서버가 확인)
  Future<List<ClubLedgerEntryModel>> fetchLedgerEntries({
    required int clubId,
    int? year,
    int? month,
    String? keyword,
    bool? isPresident,
  }) async {
    return asJsonList(
      await _api.get(
        '/api/clubs/$clubId/ledgers',
        query: {
          'year': year?.toString(),
          'month': month?.toString(),
          'keyword': keyword?.trim(),
        },
      ),
    ).map(ClubLedgerEntryModel.fromJson).toList();
  }

  /// POST /api/clubs/{clubId}/ledgers
  Future<ClubLedgerEntryModel> createLedgerEntry(
    ClubLedgerEntryModel entry, {
    bool? isPresident,
  }) async {
    final created = ClubLedgerEntryModel.fromJson(
      asJsonMap(
        await _api.post(
          '/api/clubs/${entry.clubId}/ledgers',
          body: entry.toCreateJson(),
        ),
      ),
    );
    notifyListeners();
    return created;
  }

  /// DELETE /api/clubs/{clubId}/ledgers/{ledgerId}
  Future<void> deleteLedgerEntry({
    required int clubId,
    required int ledgerId,
    bool? isPresident,
  }) async {
    await _api.delete('/api/clubs/$clubId/ledgers/$ledgerId');
    notifyListeners();
  }
}
