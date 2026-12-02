import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';

/// 처음 로그인한 사람의 가입 정보 입력 (학교 이메일 인증 직후)
class SignupScreen extends StatefulWidget {
  final String email;
  final String signupToken;

  const SignupScreen({
    super.key,
    required this.email,
    required this.signupToken,
  });

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const Color _green = Color(0xFF8CC63F);
  static const Color _buttonGreen = Color(0xFF9EC644);

  final TextEditingController _studentIdController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController();
  final TextEditingController _pwController = TextEditingController();
  final TextEditingController _pw2Controller = TextEditingController();

  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _studentIdController.dispose();
    _nameController.dispose();
    _departmentController.dispose();
    _pwController.dispose();
    _pw2Controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final studentId = _studentIdController.text.trim();
    final name = _nameController.text.trim();
    final department = _departmentController.text.trim();

    if (!RegExp(r'^\d{6,10}$').hasMatch(studentId)) {
      setState(() => _error = '학번은 숫자 6~10자리로 입력해 주세요.');
      return;
    }
    if (name.length < 2) {
      setState(() => _error = '이름을 입력해 주세요.');
      return;
    }
    final password = _pwController.text;
    final rule = AuthService.validatePassword(password);
    if (rule != null) {
      setState(() => _error = rule);
      return;
    }
    if (password != _pw2Controller.text) {
      setState(() => _error = '비밀번호가 서로 달라요.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthService.instance.signup(
        signupToken: widget.signupToken,
        studentId: studentId,
        name: name,
        password: password,
        department: department,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.isUnauthorized) {
        // 가입 시간(15분)이 지남 → 로그인 화면으로 돌아가서 다시 인증
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('인증 시간이 지났어요. 다시 인증해 주세요.')),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _label(String text, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, top: 18.0),
      child: Row(
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 14.0,
              fontWeight: FontWeight.w600,
              color: Color(0xFF424242),
            ),
          ),
          if (required)
            const Text(' *', style: TextStyle(color: Color(0xFFD64545))),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFBDBDBD), fontSize: 15.0),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: const Color(0xFF191919),
        title: const Text(
          '회원가입',
          style: TextStyle(fontSize: 17.0, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12.0),
                  const Text(
                    '거의 다 왔어요!',
                    style: TextStyle(
                      fontSize: 22.0,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF191919),
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  const Text(
                    '동아리 활동에 쓰일 정보를 입력해 주세요.',
                    style: TextStyle(fontSize: 14.0, color: Color(0xFF757575)),
                  ),
                  const SizedBox(height: 16.0),

                  // 인증된 학교 메일
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 14.0,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F9EA),
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified, color: _green, size: 20),
                        const SizedBox(width: 8.0),
                        Expanded(
                          child: Text(
                            widget.email,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF424242),
                            ),
                          ),
                        ),
                        const Text(
                          '인증 완료',
                          style: TextStyle(fontSize: 12.5, color: _green),
                        ),
                      ],
                    ),
                  ),

                  _label('학번'),
                  TextField(
                    controller: _studentIdController,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _decoration('예: 20241234'),
                  ),
                  _label('이름'),
                  TextField(
                    controller: _nameController,
                    maxLength: 20,
                    decoration: _decoration('예: 홍길동'),
                  ),
                  _label('학과', required: false),
                  TextField(
                    controller: _departmentController,
                    maxLength: 40,
                    decoration: _decoration('예: 소프트웨어학과'),
                  ),
                  _label('비밀번호'),
                  TextField(
                    controller: _pwController,
                    obscureText: _obscure,
                    decoration: _decoration('영문+숫자 8자 이상').copyWith(
                      suffixIcon: IconButton(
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
                  const SizedBox(height: 10.0),
                  TextField(
                    controller: _pw2Controller,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: _decoration('비밀번호 확인'),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 8.0),
                    child: Text(
                      '다음부터는 인증코드 없이 학교 메일 + 비밀번호로 로그인해요.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF9E9E9E)),
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 12.0),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFFD64545),
                      ),
                    ),
                  ],

                  const SizedBox(height: 28.0),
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
                              '가입하고 시작하기',
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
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
