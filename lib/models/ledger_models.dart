import 'package:flutter/foundation.dart';

enum LedgerEntryType {
  income,
  expense;

  static LedgerEntryType fromString(String? raw) {
    switch (raw?.toUpperCase()) {
      case 'INCOME':
        return LedgerEntryType.income;
      default:
        return LedgerEntryType.expense;
    }
  }

  String toApiValue() {
    switch (this) {
      case LedgerEntryType.income:
        return 'INCOME';
      case LedgerEntryType.expense:
        return 'EXPENSE';
    }
  }

  String get label {
    switch (this) {
      case LedgerEntryType.income:
        return '수입';
      case LedgerEntryType.expense:
        return '지출';
    }
  }
}

class ClubLedgerEntryModel {
  final int ledgerId;
  final int clubId;
  final int createdByUserId;
  final LedgerEntryType type;
  final DateTime transactionDate;
  final int amount;
  final String title;
  final DateTime createdAt;

  /// 증빙 영수증 사진 주소 (영수증 AI로 등록했을 때)
  final String? proofImg;

  const ClubLedgerEntryModel({
    required this.ledgerId,
    required this.clubId,
    required this.createdByUserId,
    required this.type,
    required this.transactionDate,
    required this.amount,
    required this.title,
    required this.createdAt,
    this.proofImg,
  });

  bool get isIncome => type == LedgerEntryType.income;

  String get weekdayKorean {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return weekdays[transactionDate.weekday - 1];
  }

  String get formattedListDate {
    final mm = transactionDate.month.toString().padLeft(2, '0');
    final dd = transactionDate.day.toString().padLeft(2, '0');
    return '$mm.$dd ($weekdayKorean)';
  }

  String get formattedFormDate {
    final yy = (transactionDate.year % 100).toString().padLeft(2, '0');
    return '$yy/${transactionDate.month}/${transactionDate.day}($weekdayKorean)';
  }

  String get formattedSignedAmount {
    final sign = isIncome ? '+' : '-';
    return '$sign ${formatNumberWithComma(amount)}';
  }

  static String formatNumberWithComma(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  factory ClubLedgerEntryModel.fromJson(Map<String, dynamic> json) {
    return ClubLedgerEntryModel(
      ledgerId: json['ledger_id'] as int? ?? 0,
      clubId: json['club_id'] as int? ?? 0,
      createdByUserId: json['created_by_user_id'] as int? ?? 0,
      type: LedgerEntryType.fromString(json['type']?.toString()),
      transactionDate:
          DateTime.tryParse(json['transaction_date']?.toString() ?? '') ??
          DateTime.now(),
      amount: json['amount'] as int? ?? 0,
      title: json['title']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      proofImg: (json['proof_img']?.toString().isNotEmpty ?? false)
          ? json['proof_img'].toString()
          : null,
    );
  }

  Map<String, dynamic> toCreateJson() {
    final yyyy = transactionDate.year.toString().padLeft(4, '0');
    final mm = transactionDate.month.toString().padLeft(2, '0');
    final dd = transactionDate.day.toString().padLeft(2, '0');

    return {
      'club_id': clubId,
      'created_by_user_id': createdByUserId,
      'type': type.toApiValue(),
      'transaction_date': '$yyyy-$mm-$dd',
      'amount': amount,
      'title': title,
    };
  }

  ClubLedgerEntryModel copyWith({
    int? ledgerId,
    int? clubId,
    int? createdByUserId,
    LedgerEntryType? type,
    DateTime? transactionDate,
    int? amount,
    String? title,
    DateTime? createdAt,
  }) {
    return ClubLedgerEntryModel(
      ledgerId: ledgerId ?? this.ledgerId,
      clubId: clubId ?? this.clubId,
      createdByUserId: createdByUserId ?? this.createdByUserId,
      type: type ?? this.type,
      transactionDate: transactionDate ?? this.transactionDate,
      amount: amount ?? this.amount,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// 영수증 이미지 획득 경로 (카메라 촬영 / 사진첩 선택)
enum ReceiptImageSource { camera, gallery }

/// 카메라 또는 사진첩에서 가져온 영수증 원본 데이터
class PickedReceiptImage {
  final ReceiptImageSource source;
  final Uint8List? bytes;
  final String? filePath;
  final String fileName;

  const PickedReceiptImage({
    required this.source,
    this.bytes,
    this.filePath,
    required this.fileName,
  });
}

/// 백엔드 영수증 AI(Gemini) 분석 결과 모델
class ReceiptScanResult {
  final DateTime transactionDate;
  final int amount;
  final String title;

  /// 서버에 저장된 영수증 사진 주소 (장부 증빙으로 같이 저장)
  final String? proofImg;
  final String storeName;
  final List<String> items;

  const ReceiptScanResult({
    required this.transactionDate,
    required this.amount,
    required this.title,
    this.proofImg,
    this.storeName = '',
    this.items = const [],
  });

  factory ReceiptScanResult.fromJson(Map<String, dynamic> json) {
    return ReceiptScanResult(
      transactionDate:
          DateTime.tryParse(json['transaction_date']?.toString() ?? '') ??
          DateTime.now(),
      amount:
          json['amount'] as int? ??
          int.tryParse(json['amount']?.toString() ?? '') ??
          0,
      title: json['title']?.toString() ?? '',
      proofImg: json['proof_img']?.toString(),
      storeName: json['store_name']?.toString() ?? '',
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}
