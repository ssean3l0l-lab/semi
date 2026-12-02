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
  /// proofImg: 영수증 사진 주소 (영수증 AI로 채웠을 때 증빙으로 같이 저장)
  Future<ClubLedgerEntryModel> createLedgerEntry(
    ClubLedgerEntryModel entry, {
    bool? isPresident,
    String? proofImg,
  }) async {
    final created = ClubLedgerEntryModel.fromJson(
      asJsonMap(
        await _api.post(
          '/api/clubs/${entry.clubId}/ledgers',
          body: {
            ...entry.toCreateJson(),
            if (proofImg != null) 'proof_img': proofImg,
          },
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
      maxWidth: 1600, // 너무 큰 사진은 줄여서 보냄 (글자는 충분히 읽힘)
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

  /// POST /api/clubs/{clubId}/ledgers/receipt-scan — Gemini가 영수증을 읽어 날짜·금액·내용을 돌려줌
  /// 실패하면 서버가 알려준 이유(ApiException.message)를 그대로 던짐
  Future<ReceiptScanResult> analyzeReceiptImage({
    required int clubId,
    required PickedReceiptImage image,
    bool? isPresident,
  }) async {
    final bytes = image.bytes;
    if (bytes == null) {
      throw const ApiException(400, '영수증 사진을 읽지 못했어요. 다시 선택해 주세요.');
    }
    final data = asJsonMap(
      await _api.post(
        '/api/clubs/$clubId/ledgers/receipt-scan',
        body: {
          'file_name': image.fileName,
          'mime_type': ApiClient.guessMimeType(image.fileName),
          'image_base64': base64Encode(bytes),
        },
        // AI가 붐비면 서버가 다시 시도하느라 오래 걸릴 수 있어서 넉넉히 기다림
        timeout: const Duration(seconds: 70),
      ),
    );
    return ReceiptScanResult.fromJson(data);
  }
}
