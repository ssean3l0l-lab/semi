class ClubRoleOptions {
  static const String president = '회장';
  static const String vicePresident = '부회장';
  static const String treasurer = '총무';
  static const String planningHead = '기획부장';
  static const String prHead = '홍보 부장';
  static const String managementHead = '관리 부장';
  static const String member = '부원';

  /// 직책 변경 모달 표시 순서
  static const List<String> assignableRoles = [
    president,
    vicePresident,
    treasurer,
    planningHead,
    prHead,
    managementHead,
    member,
  ];

  /// 필터 바텀시트 목록
  static const List<String> filterRoles = [
    '전체',
    president,
    vicePresident,
    treasurer,
    planningHead,
    prHead,
    managementHead,
    member,
  ];
}

class ClubMemberModel {
  final int memberId;
  final int clubId;
  final int userId;
  final String name;
  final String studentId;
  final String department;
  final String grade;
  final String role;
  final bool isCurrentUser;
  final DateTime joinedAt;

  const ClubMemberModel({
    required this.memberId,
    required this.clubId,
    required this.userId,
    required this.name,
    required this.studentId,
    required this.department,
    required this.grade,
    required this.role,
    this.isCurrentUser = false,
    required this.joinedAt,
  });

  bool get isPresident => role == ClubRoleOptions.president;

  bool get isExecutive =>
      role != ClubRoleOptions.president && role != ClubRoleOptions.member;

  factory ClubMemberModel.fromJson(Map<String, dynamic> json) {
    return ClubMemberModel(
      memberId: json['member_id'] as int? ?? json['memberId'] as int? ?? 0,
      clubId: json['club_id'] as int? ?? json['clubId'] as int? ?? 0,
      userId: json['user_id'] as int? ?? json['userId'] as int? ?? 0,
      name: json['name']?.toString() ?? '',
      studentId:
          json['student_id']?.toString() ?? json['studentId']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      role: json['role']?.toString() ?? ClubRoleOptions.member,
      isCurrentUser:
          json['is_current_user'] as bool? ??
          json['isCurrentUser'] as bool? ??
          false,
      joinedAt: json['joined_at'] != null
          ? (DateTime.tryParse(json['joined_at'].toString())?.toLocal() ?? DateTime.now())
          : (json['joinedAt'] != null
                ? (DateTime.tryParse(json['joinedAt'].toString())?.toLocal() ??
                      DateTime.now())
                : DateTime.now()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'member_id': memberId,
      'club_id': clubId,
      'user_id': userId,
      'name': name,
      'student_id': studentId,
      'department': department,
      'grade': grade,
      'role': role,
      'is_current_user': isCurrentUser,
      'joined_at': joinedAt.toIso8601String(),
    };
  }

  ClubMemberModel copyWith({
    int? memberId,
    int? clubId,
    int? userId,
    String? name,
    String? studentId,
    String? department,
    String? grade,
    String? role,
    bool? isCurrentUser,
    DateTime? joinedAt,
  }) {
    return ClubMemberModel(
      memberId: memberId ?? this.memberId,
      clubId: clubId ?? this.clubId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      studentId: studentId ?? this.studentId,
      department: department ?? this.department,
      grade: grade ?? this.grade,
      role: role ?? this.role,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }
}
