import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_logo.dart';
import 'set_password_screen.dart';
import 'signup_screen.dart';

/// 로그인 화면이 지금 보여주는 단계
enum _LoginMode {
  /// 이메일 + 비밀번호 (기본)
  password,

  /// 처음 가입: 학교 메일 인증
  signupCode,

  /// 비밀번호 찾기: 학교 메일 인증 후 새 비밀번호
  resetCode,
}

/// 학교 이메일(@g.shingu.ac.kr) 로그인
/// - 가입한 사람: 이메일 + 비밀번호로 바로 로그인 (인증코드 없음)
/// - 처음인 사람: "처음이에요" → 메일 인증 → 가입 정보 + 비밀번호 입력
/// - 비밀번호를 잊으면: "비밀번호 찾기" → 메일 인증 → 새 비밀번호
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color _green = Color(0xFF8CC63F);
  static const Color _buttonGreen = Color(0xFF9EC644);
  static const int _codeValidSec = 300; // 인증코드 5분
  static const int _resendWaitSec = 60; // 다시 받기 1분 뒤

  final TextEditingController _idController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _codeFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  _LoginMode _mode = _LoginMode.password;
  bool _codeSent = false;
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  String _email = '';
  int _remainSec = 0;
  int _resendSec = 0;
  Timer? _timer;

  bool get _isCodeMode => _mode != _LoginMode.password;

  @override
  void dispose() {
    _timer?.cancel();
    _idController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _codeFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  // ───────── 공통 ─────────

  /// 입력한 아이디 → 학교 메일 (형식이 틀리면 에러 표시 후 null)
  String? _readEmail() {
    final id = _idController.text.trim();
    if (id.isEmpty) {
      setState(() => _error = '학교 이메일 아이디를 입력해 주세요.');
      return null;
    }
    final email = AuthService.toSchoolEmail(id);
    if (!email.endsWith(AuthService.domain)) {
      setState(() => _error = '신구대학교 이메일(@g.shingu.ac.kr)만 사용할 수 있어요.');
      return null;
    }
    return email;
  }

  void _switchMode(_LoginMode mode) {
    _timer?.cancel();
    setState(() {
      _mode = mode;
      _codeSent = false;
      _error = null;
      _remainSec = 0;
      _resendSec = 0;
      _codeController.clear();
      _passwordController.clear();
    });
  }

  void _goMain() {
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ───────── 비밀번호 로그인 ─────────

  Future<void> _loginWithPassword() async {
    final email = _readEmail();
    if (email == null) return;
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = '비밀번호를 입력해 주세요.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthService.instance.loginWithPassword(email, password);
      if (mounted) _goMain();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ───────── 메일 인증 (처음 가입 / 비밀번호 찾기) ─────────

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _remainSec = _codeValidSec;
      _resendSec = _resendWaitSec;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        if (_remainSec > 0) _remainSec--;
        if (_resendSec > 0) _resendSec--;
      });
      if (_remainSec == 0 && _resendSec == 0) t.cancel();
    });
  }

  String get _remainText {
    final m = (_remainSec ~/ 60).toString();
    final s = (_remainSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _sendCode() async {
    final email = _readEmail();
    if (email == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final devMode = await AuthService.instance.sendCode(email);
      if (!mounted) return;
      setState(() {
        _email = email;
        _codeSent = true;
        _codeController.clear();
      });
      _startTimer();
      _codeFocus.requestFocus();
      _showSnack(
        devMode
            ? '서버에 메일 설정이 없어서 서버 터미널에 인증코드가 찍혔어요. (개발 모드)'
            : '$email 로 인증코드를 보냈어요.',
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() => _error = '인증코드 6자리를 입력해 주세요.');
      return;
    }
    if (_remainSec == 0) {
      setState(() => _error = '인증코드가 만료되었어요. 다시 받아 주세요.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await AuthService.instance.verifyCode(_email, code);
      if (!mounted) return;
      _timer?.cancel();
      if (result.isNewUser) {
        // 처음 온 사람 → 가입 정보 + 비밀번호
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SignupScreen(
              email: result.email,
              signupToken: result.signupToken ?? '',
            ),
          ),
        );
      } else if (_mode == _LoginMode.resetCode || !result.hasPassword) {
        // 비밀번호 찾기 또는 비밀번호가 없는 예전 계정 → 새 비밀번호 만들기
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const SetPasswordScreen()),
          (route) => false,
        );
      } else {
        _goMain();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ───────── 화면 ─────────

  InputDecoration _inputDecoration(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFBDBDBD), fontSize: 15.0),
      suffixIcon: suffix,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 16.0,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: _green, width: 2.0),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 52.0,
      child: ElevatedButton(
        onPressed: _loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _buttonGreen,
          disabledBackgroundColor: const Color(0xFFD5E5AE),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.0),
          ),
        ),
        child: _loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _emailField({required bool enabled}) {
    return TextField(
      controller: _idController,
      enabled: enabled && !_loading,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      textInputAction: _isCodeMode
          ? TextInputAction.done
          : TextInputAction.next,
      onSubmitted: (_) =>
          _isCodeMode ? _sendCode() : _passwordFocus.requestFocus(),
      decoration: _inputDecoration(
        '이메일 아이디',
        suffix: const Padding(
          padding: EdgeInsets.only(right: 14.0),
          child: Center(
            widthFactor: 1.0,
            child: Text(
              '@g.shingu.ac.kr',
              style: TextStyle(
                fontSize: 14.5,
                color: Color(0xFF616161),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _passwordModeBody() {
    return [
      _emailField(enabled: true),
      const SizedBox(height: 12.0),
      TextField(
        controller: _passwordController,
        focusNode: _passwordFocus,
        enabled: !_loading,
        obscureText: _obscure,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _loginWithPassword(),
        decoration: _inputDecoration(
          '비밀번호',
          suffix: IconButton(
            icon: Icon(
              _obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: const Color(0xFF9E9E9E),
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      ),
      if (_error != null) _errorText(),
      const SizedBox(height: 20.0),
      _primaryButton('로그인', _loginWithPassword),
      const SizedBox(height: 12.0),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            onPressed: _loading
                ? null
                : () => _switchMode(_LoginMode.signupCode),
            child: const Text(
              '처음이에요 (학교 메일 인증)',
              style: TextStyle(color: _green, fontWeight: FontWeight.w600),
            ),
          ),
          const Text('|', style: TextStyle(color: Color(0xFFE0E0E0))),
          TextButton(
            onPressed: _loading
                ? null
                : () => _switchMode(_LoginMode.resetCode),
            child: const Text(
              '비밀번호 찾기',
              style: TextStyle(color: Color(0xFF757575)),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _codeModeBody() {
    return [
      _emailField(enabled: !_codeSent),
      if (_codeSent) ...[
        const SizedBox(height: 12.0),
        TextField(
          controller: _codeController,
          focusNode: _codeFocus,
          enabled: !_loading,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _verify(),
          style: const TextStyle(
            fontSize: 18.0,
            letterSpacing: 6.0,
            fontWeight: FontWeight.w600,
          ),
          decoration: _inputDecoration(
            '인증코드 6자리',
            suffix: Padding(
              padding: const EdgeInsets.only(right: 14.0),
              child: Center(
                widthFactor: 1.0,
                child: Text(
                  _remainSec > 0 ? _remainText : '만료됨',
                  style: TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w600,
                    color: _remainSec > 60 ? _green : const Color(0xFFD64545),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4.0),
        Row(
          children: [
            TextButton(
              onPressed: _loading
                  ? null
                  : () {
                      _timer?.cancel();
                      setState(() {
                        _codeSent = false;
                        _error = null;
                        _codeController.clear();
                      });
                    },
              child: const Text(
                '이메일 다시 입력',
                style: TextStyle(color: Color(0xFF757575)),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: (_loading || _resendSec > 0) ? null : _sendCode,
              child: Text(
                _resendSec > 0 ? '코드 다시 받기 ($_resendSec초)' : '코드 다시 받기',
                style: TextStyle(
                  color: _resendSec > 0 ? const Color(0xFFBDBDBD) : _green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
      if (_error != null) _errorText(),
      const SizedBox(height: 20.0),
      _codeSent
          ? _primaryButton('확인', _verify)
          : _primaryButton('인증코드 받기', _sendCode),
      const SizedBox(height: 12.0),
      TextButton(
        onPressed: _loading ? null : () => _switchMode(_LoginMode.password),
        child: const Text(
          '이미 가입했어요 · 비밀번호로 로그인',
          style: TextStyle(color: Color(0xFF757575)),
        ),
      ),
    ];
  }

  Widget _errorText() {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          _error!,
          style: const TextStyle(fontSize: 13.5, color: Color(0xFFD64545)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (_mode) {
      _LoginMode.password => (
        '학교 이메일로 로그인',
        '신구대학교 구글 계정(@g.shingu.ac.kr)과 비밀번호로 로그인해요.',
      ),
      _LoginMode.signupCode => (
        '처음 오셨군요!',
        '학교 메일로 인증코드를 보내드려요. 인증은 처음 한 번만 하면 돼요.',
      ),
      _LoginMode.resetCode => ('비밀번호 찾기', '학교 메일 인증 후 새 비밀번호를 만들 수 있어요.'),
    };

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const SizedBox(height: 40.0),
                  const AppLogo(size: 96.0),
                  const SizedBox(height: 16.0),
                  const Text(
                    'SHINGU UNIVERSITY',
                    style: TextStyle(
                      fontSize: 14.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF354458),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 40.0),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF191919),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF757575),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20.0),
                  ...(_isCodeMode ? _codeModeBody() : _passwordModeBody()),
                  const SizedBox(height: 40.0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
