import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../widgets/app_logo.dart';
import '../../widgets/highlighted_text.dart';
import '../../widgets/page_indicator.dart';
import 'login_screen.dart';
import '../../widgets/app_image.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  Timer? _splashTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(seconds: 2), _goToOnboardingPages);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 첫 화면(2초) 동안 소개 슬라이드 사진 3장을 미리 받아 둠 → 넘기자마자 바로 보임
    for (final path in const [
      'assets/images/onboarding_phone.png',
      'assets/images/onboarding_phone2.png',
      'assets/images/onboarding_phone3.png',
    ]) {
      precacheImage(AssetImage(path), context).ignore();
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  void _goToOnboardingPages() {
    if (_navigated || !mounted) return;
    _navigated = true;
    _splashTimer?.cancel();

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const OnboardingFlowScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goToOnboardingPages,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SizedBox(height: 60.0),

                // 1. 상단 앱 로고
                AppLogo(size: 96.0),

                SizedBox(height: 36.0),

                // 2. 메인 타이틀 (포인트 강조 문구)
                HighlightedText(highlight: '신', text: '구대학교'),
                SizedBox(height: 4.0),
                HighlightedText(highlight: '동', text: '아리 앱에서'),
                SizedBox(height: 4.0),
                Text(
                  '특별함을 만나다',
                  style: TextStyle(
                    fontSize: 32.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                    height: 1.25,
                    letterSpacing: -0.5,
                  ),
                ),

                SizedBox(height: 48.0),

                // 3. 서브 타이틀 설명 문구
                Text(
                  '동아리 구경부터\n모집까지',
                  style: TextStyle(
                    fontSize: 20.0,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF505050),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 중간 콘텐츠만 좌우로 전환되고, 하단 페이지 인디케이터는 고정된 온보딩 컨테이너
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _handleLoginTap() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // 상단·중앙 슬라이드 영역만 좌우 스와이프로 전환
            Expanded(
              child: ScrollConfiguration(
                behavior: const MaterialScrollBehavior().copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                  },
                ),
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  children: [
                    // 1페이지: 추천 동아리 소개
                    _buildMockupSlide(
                      title: RichText(
                        textAlign: TextAlign.center,
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 24.0,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191919),
                            height: 1.35,
                            letterSpacing: -0.5,
                          ),
                          children: [
                            TextSpan(text: '나만을 위한 추천 동아리부터\n지금 가장 '),
                            TextSpan(
                              text: '핫한',
                              style: TextStyle(color: Color(0xFFFF522A)),
                            ),
                            TextSpan(text: ' 동아리까지!'),
                          ],
                        ),
                      ),
                      imagePath: 'assets/images/onboarding_phone.png',
                      fallbackText: 'onboarding_phone.png 파일 필요',
                    ),

                    // 2페이지: 원 터치 지원서 제출
                    _buildMockupSlide(
                      title: RichText(
                        textAlign: TextAlign.center,
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 28.0,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191919),
                            height: 1.35,
                            letterSpacing: -0.5,
                          ),
                          children: [
                            TextSpan(
                              text: '원 터치',
                              style: TextStyle(color: Color(0xFFFF522A)),
                            ),
                            TextSpan(text: ' 지원서 제출!'),
                          ],
                        ),
                      ),
                      imagePath: 'assets/images/onboarding_phone2.png',
                      fallbackText: 'onboarding_phone2.png 파일 필요',
                    ),

                    // 3페이지: 실시간 소통
                    _buildMockupSlide(
                      title: const Text(
                        '질문부터 자유 수다까지!\n동아리원들과 실시간 소통하기',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24.0,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF191919),
                          height: 1.35,
                          letterSpacing: -0.5,
                        ),
                      ),
                      imagePath: 'assets/images/onboarding_phone3.png',
                      fallbackText: 'onboarding_phone3.png 파일 필요',
                    ),

                    // 4페이지: Shindong 시작 및 로그인하기 버튼
                    _buildFinalLoginSlide(),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24.0),

            // 하단 페이지 인디케이터 (화면 전환 시에도 고정)
            PageIndicator(currentIndex: _currentPage),

            const SizedBox(height: 32.0),
          ],
        ),
      ),
    );
  }

  Widget _buildMockupSlide({
    required Widget title,
    required String imagePath,
    required String fallbackText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        children: [
          const SizedBox(height: 48.0),
          title,
          const SizedBox(height: 28.0),
          Expanded(
            child: Center(
              child: appImage(
                imagePath,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 16.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F8F9),
                      borderRadius: BorderRadius.circular(36.0),
                      border: Border.all(color: const Color(0xFFE0E0E0)),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.image_not_supported_outlined,
                            size: 48,
                            color: Color(0xFFBDBDBD),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            fallbackText,
                            style: const TextStyle(
                              color: Color(0xFF757575),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinalLoginSlide() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        children: [
          const Spacer(flex: 2),

          // 중앙 상단 로고 이미지
          const AppLogo(size: 110.0),

          const SizedBox(height: 24.0),

          // 앱 영문 타이틀
          const Text(
            'Shindong',
            style: TextStyle(
              fontSize: 36.0,
              fontWeight: FontWeight.bold,
              color: Color(0xFF191919),
              letterSpacing: -0.5,
            ),
          ),

          const SizedBox(height: 16.0),

          // 서브 설명 문구
          const Text(
            '당신의 즐거운 대학 생활을 위한\n신구대 전용 동아리 통합 플랫폼',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18.0,
              fontWeight: FontWeight.w500,
              color: Color(0xFF424242),
              height: 1.4,
              letterSpacing: -0.5,
            ),
          ),

          const Spacer(flex: 3),

          // 로그인하기 버튼
          SizedBox(
            width: double.infinity,
            height: 52.0,
            child: ElevatedButton(
              onPressed: _handleLoginTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9EC644),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.0),
                ),
              ),
              child: const Text(
                '로그인하기',
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),

          const SizedBox(height: 8.0),
        ],
      ),
    );
  }
}
