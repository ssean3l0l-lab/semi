import 'api_client.dart';
import 'club_repository.dart';
import 'user_session.dart';

/// 인증코드 확인 결과
class EmailVerifyResult {
  /// true: 처음 온 사람 → 가입 정보 입력 화면으로
  final bool isNewUser;

  /// 가입할 때 서버에 같이 보내는 임시 토큰 (15분 유효)
  final String? signupToken;
  final String email;

  /// 이미 가입했는데 비밀번호가 없는 계정 (예전 계정) → 비밀번호 설정 화면으로
  final bool hasPassword;

  const EmailVerifyResult({
    required this.isNewUser,
    required this.email,
    this.signupToken,
    this.hasPassword = true,
  });
}

/// 학교 이메일(@g.shingu.ac.kr) 로그인
///
/// - 처음 한 번만 메일 인증: [sendCode] → [verifyCode] → [signup] (비밀번호도 이때 만듦)
/// - 다음부터: [loginWithPassword] (인증코드 없이)
/// - 비밀번호를 잊으면: [sendCode] → [verifyCode] → [setPassword]
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String domain = '@g.shingu.ac.kr';

  final ApiClient _api = ApiClient.instance;

  bool get isLoggedIn => UserSession.isAuthenticated;

  /// "yeseul" 또는 "yeseul@g.shingu.ac.kr" → "yeseul@g.shingu.ac.kr"
  static String toSchoolEmail(String input) {
    final trimmed = input.trim().toLowerCase();
    if (trimmed.contains('@')) return trimmed;
    return '$trimmed$domain';
  }

  /// 인증코드 보내기. 반환값: 서버에 메일 설정이 없어서 서버 로그에만 코드가 찍혔는지(개발 모드)
  Future<bool> sendCode(String email) async {
    final data = asJsonMap(
      await _api.post('/api/auth/email/send-code', body: {'email': email}),
    );
    return data['devMode'] == true;
  }

  Future<EmailVerifyResult> verifyCode(String email, String code) async {
    final data = asJsonMap(
      await _api.post(
        '/api/auth/email/verify',
        body: {'email': email, 'code': code.trim()},
      ),
    );
    if (data['isNewUser'] == true) {
      return EmailVerifyResult(
        isNewUser: true,
        email: email,
        signupToken: data['signupToken']?.toString(),
      );
    }
    await _applyLogin(data);
    final user = asJsonMap(data['user']);
    return EmailVerifyResult(
      isNewUser: false,
      email: email,
      hasPassword: user['hasPassword'] != false,
    );
  }

  /// 이메일 + 비밀번호 로그인 (가입한 사람은 인증코드 없이)
  Future<void> loginWithPassword(String email, String password) async {
    final data = asJsonMap(
      await _api.post(
        '/api/auth/email/login',
        body: {'email': email, 'password': password},
      ),
    );
    await _applyLogin(data);
  }

  /// 비밀번호 설정/변경 (로그인한 상태에서)
  Future<void> setPassword(String password) async {
    await _api.put('/api/auth/password', body: {'password': password});
  }

  /// 비밀번호 규칙 (서버와 같음): 8~64자, 영문과 숫자 모두
  static String? validatePassword(String pw) {
    if (pw.length < 8 || pw.length > 64) return '비밀번호는 8~64자로 입력해 주세요.';
    if (!RegExp(r'[A-Za-z]').hasMatch(pw) || !RegExp(r'\d').hasMatch(pw)) {
      return '비밀번호에 영문과 숫자를 모두 넣어 주세요.';
    }
    return null;
  }

  Future<void> signup({
    required String signupToken,
    required String studentId,
    required String name,
    required String password,
    String? department,
  }) async {
    final data = asJsonMap(
      await _api.post(
        '/api/auth/email/signup',
        body: {
          'signupToken': signupToken,
          'stId': studentId.trim(),
          'name': name.trim(),
          'password': password,
          if (department != null && department.trim().isNotEmpty)
            'department': department.trim(),
        },
      ),
    );
    await _applyLogin(data);
  }

  /// 앱 시작 시: 저장된 토큰이 있으면 자동 로그인. 반환값: 로그인 상태인지
  Future<bool> restoreSession() async {
    await _api.loadToken();
    if (!_api.hasToken) return false;
    try {
      final data = asJsonMap(await _api.get('/api/auth/me'));
      UserSession.setAuthenticatedUser(
        ShinguUserAccount.fromJson(asJsonMap(data['user'])),
      );
      await ClubRepository.instance.bootstrap();
      return true;
    } on ApiException catch (_) {
      // 토큰 만료(401)면 ApiClient가 토큰을 지움. 서버에 못 붙어도 로그인 화면으로
      return false;
    } on FormatException catch (_) {
      await _api.setToken(null);
      return false;
    }
  }

  /// 내 정보 다시 받기 (회장 권한 위임 뒤 회장 UI 여부 갱신 등)
  Future<void> refreshMe() async {
    final data = asJsonMap(await _api.get('/api/auth/me'));
    UserSession.setAuthenticatedUser(
      ShinguUserAccount.fromJson(asJsonMap(data['user'])),
    );
  }

  Future<void> logout() async {
    await _api.setToken(null);
    UserSession.clear();
    ClubRepository.instance.clear();
  }

  Future<void> _applyLogin(Map<String, dynamic> data) async {
    final token = data['token']?.toString();
    if (token == null || token.isEmpty) {
      throw const ApiException(500, '로그인 응답이 올바르지 않아요.');
    }
    final account = ShinguUserAccount.fromJson(asJsonMap(data['user']));
    await _api.setToken(token);
    UserSession.setAuthenticatedUser(account);
    await ClubRepository.instance.bootstrap();
  }
}
