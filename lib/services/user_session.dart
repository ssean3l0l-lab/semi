import '../config/app_role.dart';

class ShinguUserAccount {
  final int userId;
  final String email;
  final String name;
  final String nickname;
  final String? profileImageUrl;
  final bool isPresident;
  final String studentId;
  final String department;

  const ShinguUserAccount({
    required this.userId,
    required this.email,
    required this.name,
    required this.nickname,
    this.profileImageUrl,
    this.isPresident = false,
    this.studentId = '',
    this.department = '',
  });

  factory ShinguUserAccount.fromJson(Map<String, dynamic> json) {
    final email = (json['email'] ?? '').toString().trim();
    if (!UserSession.isValidShinguGoogleEmail(email)) {
      throw FormatException('신구대학교 구글 계정(@g.shingu.ac.kr)만 사용할 수 있습니다: $email');
    }
    return ShinguUserAccount(
      userId: json['userId'] is int
          ? json['userId'] as int
          : int.tryParse(json['userId'].toString()) ?? 0,
      email: email,
      name: (json['name'] ?? '').toString(),
      nickname: (json['nickname'] ?? json['name'] ?? '').toString(),
      profileImageUrl: json['profileImageUrl']?.toString(),
      isPresident: json['isPresident'] == true,
      studentId: (json['st_id'] ?? json['studentId'] ?? '').toString(),
      department: (json['department'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'email': email,
      'name': name,
      'nickname': nickname,
      'profileImageUrl': profileImageUrl,
      'isPresident': isPresident,
      'studentId': studentId,
      'department': department,
    };
  }
}

class UserSession {
  UserSession._();

  static const String allowedDomain = '@g.shingu.ac.kr';

  static const ShinguUserAccount _guest = ShinguUserAccount(
    userId: 1001,
    email: '202512345@g.shingu.ac.kr',
    name: '유현우',
    nickname: '유현우',
    isPresident: false,
  );

  static ShinguUserAccount _currentUser = _guest;
  static bool _authenticated = false;

  /// 이메일 인증으로 로그인한 상태인지
  static bool get isAuthenticated => _authenticated;

  static bool isValidShinguGoogleEmail(String email) {
    final normalized = email.trim().toLowerCase();
    return normalized.endsWith(allowedDomain) &&
        normalized.length > allowedDomain.length;
  }

  static ShinguUserAccount get currentUser {
    if (!_authenticated &&
        AppRole.isPresident &&
        _currentUser.nickname == '유현우') {
      return const ShinguUserAccount(
        userId: 1000,
        email: 'president@g.shingu.ac.kr',
        name: '회장 김신구',
        nickname: '회장 김신구',
        isPresident: true,
      );
    }
    return _currentUser;
  }

  static int get currentUserId => currentUser.userId;
  static String get currentEmail => currentUser.email;
  static String get currentNickname => currentUser.nickname;

  /// 학교 이메일 인증 로그인 완료 후 백엔드 응답으로 세션 초기화
  static void setAuthenticatedUser(ShinguUserAccount account) {
    if (!isValidShinguGoogleEmail(account.email)) {
      throw ArgumentError('학교 전용 구글 계정(@g.shingu.ac.kr)으로만 로그인할 수 있습니다.');
    }
    _currentUser = account;
    _authenticated = true;
    // 동아리 회장인 계정이면 회장 UI, 아니면 회원 UI
    AppRole.isPresident = account.isPresident;
  }

  /// 로그아웃
  static void clear() {
    _currentUser = _guest;
    _authenticated = false;
  }
}
