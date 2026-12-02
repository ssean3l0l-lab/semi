import 'package:flutter/foundation.dart';

import '../config/app_role.dart';
import '../models/ledger_models.dart';

class LedgerRepository extends ChangeNotifier {
  LedgerRepository._();
  static final LedgerRepository instance = LedgerRepository._();

  static const List<String> _chosungList = [
    'ㄱ',
    'ㄲ',
    'ㄴ',
    'ㄷ',
    'ㄸ',
    'ㄹ',
    'ㅁ',
    'ㅂ',
    'ㅃ',
    'ㅅ',
    'ㅆ',
    'ㅇ',
    'ㅈ',
    'ㅉ',
    'ㅊ',
    'ㅋ',
    'ㅌ',
    'ㅍ',
    'ㅎ',
  ];

  void _ensurePresidentAccess({bool? isPresidentOverride}) {
    final hasAccess = isPresidentOverride ?? AppRole.isPresident;
    if (!hasAccess) {
      throw StateError('동아리 회장만 접근할 수 있는 기능입니다.');
    }
  }

  String _extractChosung(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      if (rune >= 0xAC00 && rune <= 0xD7A3) {
        final index = (rune - 0xAC00) ~/ (21 * 28);
        buffer.write(_chosungList[index]);
      } else {
        buffer.write(String.fromCharCode(rune));
      }
    }
    return buffer.toString();
  }

  bool _matchesKeyword(String source, String keyword) {
    final normalizedSource = source.toLowerCase().replaceAll(' ', '');
    final normalizedQuery = keyword.toLowerCase().replaceAll(' ', '');
    if (normalizedSource.contains(normalizedQuery)) return true;

    final chosungSource = _extractChosung(normalizedSource);
    return chosungSource.contains(normalizedQuery);
  }

  /// GET /api/clubs/{clubId}/ledgers?year={year}&month={month}&keyword={keyword}
  Future<List<ClubLedgerEntryModel>> fetchLedgerEntries({
    required int clubId,
    int? year,
    int? month,
    String? keyword,
    bool? isPresident,
  }) async {
    _ensurePresidentAccess(isPresidentOverride: isPresident);
    await Future.delayed(const Duration(milliseconds: 120));

    final rawList = List<ClubLedgerEntryModel>.from(
      _entriesByClub[clubId] ?? const [],
    );

    final trimmedKeyword = keyword?.trim() ?? '';

    final filtered = rawList.where((entry) {
      if (year != null && entry.transactionDate.year != year) {
        return false;
      }
      if (month != null && entry.transactionDate.month != month) {
        return false;
      }
      if (trimmedKeyword.isNotEmpty) {
        return _matchesKeyword(entry.title, trimmedKeyword) ||
            entry.amount.toString().contains(trimmedKeyword);
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final dateCompare = b.transactionDate.compareTo(a.transactionDate);
      if (dateCompare != 0) return dateCompare;
      return b.ledgerId.compareTo(a.ledgerId);
    });

    return filtered;
  }

  /// POST /api/clubs/{clubId}/ledgers
  Future<ClubLedgerEntryModel> createLedgerEntry(
    ClubLedgerEntryModel entry, {
    bool? isPresident,
  }) async {
    _ensurePresidentAccess(isPresidentOverride: isPresident);
    await Future.delayed(const Duration(milliseconds: 150));

    final list = _entriesByClub.putIfAbsent(entry.clubId, () => []);
    final now = DateTime.now();
    final created = entry.copyWith(
      ledgerId: now.microsecondsSinceEpoch,
      createdAt: now,
    );

    list.insert(0, created);
    notifyListeners();
    return created;
  }

  /// DELETE /api/clubs/{clubId}/ledgers/{ledgerId}
  Future<void> deleteLedgerEntry({
    required int clubId,
    required int ledgerId,
    bool? isPresident,
  }) async {
    _ensurePresidentAccess(isPresidentOverride: isPresident);
    await Future.delayed(const Duration(milliseconds: 120));

    final list = _entriesByClub[clubId];
    if (list == null) return;
    list.removeWhere((item) => item.ledgerId == ledgerId);
    notifyListeners();
  }

  /// 사용자 카메라 / 사진첩 권한 요청 및 영수증 이미지 획득
  /// TODO: 추후 permission_handler(Permission.camera / Permission.photos) 및
  ///       image_picker(ImagePicker().pickImage) 연동 시 이 메서드 내부만 교체하면 됩니다.
  Future<PickedReceiptImage?> pickReceiptImage({
    required ReceiptImageSource source,
    bool? isPresident,
  }) async {
    _ensurePresidentAccess(isPresidentOverride: isPresident);
    await Future.delayed(const Duration(milliseconds: 150));

    // 권한 거부 시 null 또는 권한 안내 예외를 반환하도록 확장 가능
    return PickedReceiptImage(
      source: source,
      bytes: null,
      filePath: null,
      fileName: source == ReceiptImageSource.camera
          ? 'receipt_camera.jpg'
          : 'receipt_gallery.jpg',
    );
  }

  /// POST /api/clubs/{clubId}/ledgers/receipt-ocr (Multipart Image Upload)
  /// TODO: 추후 백엔드 AI 영수증 분석 API 연동 시 image.bytes / image.filePath 전송으로 교체
  Future<ReceiptScanResult> analyzeReceiptImage({
    required int clubId,
    required PickedReceiptImage image,
    bool? isPresident,
  }) async {
    _ensurePresidentAccess(isPresidentOverride: isPresident);
    await Future.delayed(const Duration(milliseconds: 1200));

    return ReceiptScanResult(
      transactionDate: DateTime(2026, 12, 15),
      amount: 8550,
      title: '동아리 간식 및 소모품 구매',
    );
  }

  static final Map<int, List<ClubLedgerEntryModel>> _entriesByClub = {
    1: [
      ClubLedgerEntryModel(
        ledgerId: 1001,
        clubId: 1,
        createdByUserId: 1001,
        type: LedgerEntryType.expense,
        transactionDate: DateTime(2026, 12, 13),
        amount: 42500,
        title: '정기 모임 간식 구매',
        createdAt: DateTime(2026, 12, 13, 19, 30),
      ),
      ClubLedgerEntryModel(
        ledgerId: 1002,
        clubId: 1,
        createdByUserId: 1001,
        type: LedgerEntryType.expense,
        transactionDate: DateTime(2026, 12, 12),
        amount: 180000,
        title: '연합 해커톤 장소 대관',
        createdAt: DateTime(2026, 12, 12, 15, 10),
      ),
      ClubLedgerEntryModel(
        ledgerId: 1003,
        clubId: 1,
        createdByUserId: 1001,
        type: LedgerEntryType.income,
        transactionDate: DateTime(2026, 12, 9),
        amount: 270000,
        title: '12월 정기 회비 입금',
        createdAt: DateTime(2026, 12, 9, 11, 20),
      ),
      ClubLedgerEntryModel(
        ledgerId: 1004,
        clubId: 1,
        createdByUserId: 1001,
        type: LedgerEntryType.income,
        transactionDate: DateTime(2026, 3, 10),
        amount: 320000,
        title: '1학기 신입 부원 회비 입금',
        createdAt: DateTime(2026, 3, 10, 14, 0),
      ),
      ClubLedgerEntryModel(
        ledgerId: 1005,
        clubId: 1,
        createdByUserId: 1001,
        type: LedgerEntryType.expense,
        transactionDate: DateTime(2026, 3, 14),
        amount: 68000,
        title: '개강총회 다과 및 음료 구매',
        createdAt: DateTime(2026, 3, 14, 18, 45),
      ),
    ],
    9: [
      ClubLedgerEntryModel(
        ledgerId: 9001,
        clubId: 9,
        createdByUserId: 1001,
        type: LedgerEntryType.income,
        transactionDate: DateTime(2026, 12, 5),
        amount: 210000,
        title: '12월 정기 회비 입금',
        createdAt: DateTime(2026, 12, 5, 10, 0),
      ),
      ClubLedgerEntryModel(
        ledgerId: 9002,
        clubId: 9,
        createdByUserId: 1001,
        type: LedgerEntryType.expense,
        transactionDate: DateTime(2026, 12, 14),
        amount: 54000,
        title: '필름 현상 및 스캔 비용',
        createdAt: DateTime(2026, 12, 14, 16, 20),
      ),
    ],
  };
}
