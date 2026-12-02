class ClubFeeRecordModel {
  final int feeId;
  final int clubId;
  final int userId;
  final String memberName;
  final String studentId;
  final int year;
  final int month;
  final bool isPaid;
  final DateTime? paidAt;

  const ClubFeeRecordModel({
    required this.feeId,
    required this.clubId,
    required this.userId,
    required this.memberName,
    required this.studentId,
    required this.year,
    required this.month,
    required this.isPaid,
    this.paidAt,
  });

  factory ClubFeeRecordModel.fromJson(Map<String, dynamic> json) {
    return ClubFeeRecordModel(
      feeId: json['fee_id'] as int? ?? json['feeId'] as int? ?? 0,
      clubId: json['club_id'] as int? ?? json['clubId'] as int? ?? 0,
      userId: json['user_id'] as int? ?? json['userId'] as int? ?? 0,
      memberName:
          json['member_name']?.toString() ??
          json['memberName']?.toString() ??
          '',
      studentId:
          json['student_id']?.toString() ?? json['studentId']?.toString() ?? '',
      year: json['year'] as int? ?? DateTime.now().year,
      month: json['month'] as int? ?? DateTime.now().month,
      isPaid: json['is_paid'] as bool? ?? json['isPaid'] as bool? ?? false,
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'].toString())?.toLocal()
          : (json['paidAt'] != null
                ? DateTime.tryParse(json['paidAt'].toString())?.toLocal()
                : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fee_id': feeId,
      'club_id': clubId,
      'user_id': userId,
      'member_name': memberName,
      'student_id': studentId,
      'year': year,
      'month': month,
      'is_paid': isPaid,
      'paid_at': paidAt?.toIso8601String(),
    };
  }

  ClubFeeRecordModel copyWith({
    int? feeId,
    int? clubId,
    int? userId,
    String? memberName,
    String? studentId,
    int? year,
    int? month,
    bool? isPaid,
    DateTime? paidAt,
    bool clearPaidAt = false,
  }) {
    return ClubFeeRecordModel(
      feeId: feeId ?? this.feeId,
      clubId: clubId ?? this.clubId,
      userId: userId ?? this.userId,
      memberName: memberName ?? this.memberName,
      studentId: studentId ?? this.studentId,
      year: year ?? this.year,
      month: month ?? this.month,
      isPaid: isPaid ?? this.isPaid,
      paidAt: clearPaidAt ? null : (paidAt ?? this.paidAt),
    );
  }
}

class ClubFeeSummary {
  final int paidCount;
  final int unpaidCount;

  const ClubFeeSummary({required this.paidCount, required this.unpaidCount});

  int get totalCount => paidCount + unpaidCount;
}
