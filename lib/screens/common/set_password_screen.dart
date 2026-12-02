import 'package:flutter/material.dart';

import '../../main.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';

/// 새 비밀번호 만들기 (비밀번호 찾기 / 비밀번호 없이 가입했던 예전 계정)
/// 메일 인증으로 이미 로그인된 상태에서 열림
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  static const Color _green = Color(0xFF8CC63F);
  static const Color _buttonGreen = Color(0xFF9EC644);

  final TextEditingController _pwController = TextEditingController();
  final TextEditingController _pw2Controller = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _pwController.dispose();
    _pw2Controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pw = _pwController.text;
    final rule = AuthService.validatePassword(pw);
    if (rule != null) {
      setState(() => _error = rule);
      return;
    }
    if (pw != _pw2Controller.text) {
      setState(() => _error = '비밀번호가 서로 달라요.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthService.instance.setPassword(pw);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('비밀번호를 만들었어요. 다음부터는 비밀번호로 로그인하세요.')),
      );
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFBDBDBD), fontSize: 15.0),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 16.0,
      ),
      suffixIcon: IconButton(
        icon: Icon(
          _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: const Color(0xFF9E9E9E),
        ),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.0),
        borderSide: const BorderSide(color: _green, width: 2.0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 60.0),
                  const Text(
                    '새 비밀번호 만들기',
                    style: TextStyle(
                      fontSize: 22.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  const Text(
                    '다음부터는 인증코드 없이 이 비밀번호로 로그인해요.\n영문과 숫자를 섞어 8자 이상으로 만들어 주세요.',
                    style: TextStyle(fontSize: 14.0, color: Color(0xFF757575)),
                  ),
                  const SizedBox(height: 24.0),
                  TextField(
                    controller: _pwController,
                    obscureText: _obscure,
                    decoration: _decoration('새 비밀번호'),
                  ),
                  const SizedBox(height: 12.0),
                  TextField(
                    controller: _pw2Controller,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: _decoration('새 비밀번호 확인'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10.0),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFFD64545),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24.0),
                  SizedBox(
                    width: double.infinity,
                    height: 52.0,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _submit,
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
                          : const Text(
                              '비밀번호 저장하고 시작하기',
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
