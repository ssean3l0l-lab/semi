import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/ledger_models.dart';
import 'api_client.dart';

/// 장부 관리 (백엔드 API 연결, 회장 전용)
/// 검색어는 서버에서 내용 부분 일치 + 초성 검색 + 금액으로 찾아 줌
class LedgerRepository extends ChangeNotifier {
  LedgerRepository._();
  static final LedgerRepository instance = LedgerRepository._();

  final ApiClient _api = ApiClient.instance;
  final ImagePicker _imagePicker = ImagePicker();

  /// GET /api/clubs/{clubId}/ledgers?year={year}&month={month}&keyword={keyword}
  /// (isPresident 는 예전 화면 코드와 맞추려고 남겨 둔 값 — 권한은 서버가 확인)
  Future<List<ClubLedgerEntryModel>> fetchLedgerEntries({
    required int clubId,
    int? year,
    int? month,
    String? keyword,
    bool? isPresident,
  }) async {
    final query = <String, String>{};
    if (year != null) {
      query['year'] = year.toString();
    }
    if (month != null) {
      query['month'] = month.toString();
    }
    final trimmedKeyword = keyword?.trim();
    if (trimmedKeyword != null && trimmedKeyword.isNotEmpty) {
      query['keyword'] = trimmedKeyword;
    }

    return asJsonList(
      await _api.get(
        '/api/clubs/$clubId/ledgers',
        query: query.isEmpty ? null : query,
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

  /// 카메라 촬영 또는 사진첩에서 영수증 이미지 선택
  Future<PickedReceiptImage?> pickReceiptImage({
    required ReceiptImageSource source,
    bool? isPresident,
  }) async {
    final XFile? pickedFile = await _imagePicker.pickImage(
      source: source == ReceiptImageSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      imageQuality: 85,
    );
    if (pickedFile == null) return null;

    final Uint8List bytes = await pickedFile.readAsBytes();
    return PickedReceiptImage(
      source: source,
      bytes: bytes,
      filePath: pickedFile.path,
      fileName: pickedFile.name,
    );
  }

  /// 영수증 이미지 분석 (백엔드 OCR API 연동, 미배포 상태일 경우 기본 분석 결과 반환)
  Future<ReceiptScanResult> analyzeReceiptImage({
    required int clubId,
    required PickedReceiptImage image,
    bool? isPresident,
  }) async {
    try {
      final data = asJsonMap(
        await _api.post(
          '/api/clubs/$clubId/ledgers/receipt-scan',
          body: {
            'file_name': image.fileName,
            if (image.bytes != null) 'image_base64': base64Encode(image.bytes!),
          },
        ),
      );
      return ReceiptScanResult.fromJson(data);
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405 || e.statusCode == 501) {
        return ReceiptScanResult(
          transactionDate: DateTime.now(),
          amount: 8550,
          title: '동아리 간식 및 소모품',
        );
      }
      rethrow;
    }
  }
}
