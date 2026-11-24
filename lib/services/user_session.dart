import '../config/app_role.dart';

class ShinguUserAccount {
  final int userId;
  final String email;
  final String name;
  final String nickname;
  final String? profileImageUrl;
  final bool isPresident;

  const ShinguUserAccount({
    required this.userId,
    required this.email,
    required this.name,
    required this.nickname,
    this.profileImageUrl,
    this.isPresident = false,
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
    };
  }
}

class UserSession {
  UserSession._();

  static const String allowedDomain = '@g.shingu.ac.kr';

  static ShinguUserAccount _currentUser = const ShinguUserAccount(
    userId: 1001,
    email: '202512345@g.shingu.ac.kr',
    name: '유현우',
    nickname: '유현우',
    isPresident: false,
  );

  static bool isValidShinguGoogleEmail(String email) {
    final normalized = email.trim().toLowerCase();
    return normalized.endsWith(allowedDomain) &&
        normalized.length > allowedDomain.length;
  }

  static ShinguUserAccount get currentUser {
    if (AppRole.isPresident && _currentUser.nickname == '유현우') {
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

  /// 구글 OAuth 로그인 완료 후 백엔드 응답으로 세션 초기화
  static void setAuthenticatedUser(ShinguUserAccount account) {
    if (!isValidShinguGoogleEmail(account.email)) {
      throw ArgumentError('학교 전용 구글 계정(@g.shingu.ac.kr)으로만 로그인할 수 있습니다.');
    }
    _currentUser = account;
  }
}
