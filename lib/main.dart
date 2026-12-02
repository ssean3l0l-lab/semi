import 'package:flutter/material.dart';

import 'screens/common/explore_screen.dart';
import 'screens/common/board_screen.dart';
import 'screens/common/home_screen.dart';
import 'screens/common/notification_screen.dart';
import 'screens/common/my_page_screen.dart';
import 'screens/common/onboarding_screen.dart';
import 'services/auth_service.dart';
import 'services/share_router.dart';
import 'services/share_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 공유 링크로 열었으면 기억해 뒀다가 로그인 후 그 글을 열어 줌
  ShareService.captureFromUrl();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '신구대학교 동아리 통합 앱',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Pretendard',
        primaryColor: const Color(0xFF8CC63F),
      ),
      home: const AuthGate(),
    );
  }
}

/// 앱 시작 화면: 저장된 로그인이 있으면 메인, 없으면 온보딩(소개) → 학교 이메일 로그인
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Future<bool> _restore = AuthService.instance.restoreSession();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _restore,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
            ),
          );
        }
        // 로그인돼 있으면 온보딩 없이 바로 메인, 아니면 온보딩 → 로그인
        return snapshot.data == true
            ? const MainNavigationScreen()
            : const OnboardingScreen();
      },
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 2; // 홈 화면을 기본으로 설정

  @override
  void initState() {
    super.initState();
    // 공유 링크로 들어왔다면 메인 화면이 뜬 뒤 그 글/배너/소식을 바로 열기
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShareRouter.openPending(context);
    });
  }

  // 제작된 5개의 화면을 순서대로 리스트에 배치
  final List<Widget> _screens = const [
    ExploreScreen(),
    BoardScreen(),
    HomeScreen(),
    NotificationScreen(),
    MyPageScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF8CC63F),
        unselectedItemColor: const Color(0xFFBDBDBD),
        selectedFontSize: 12.0,
        unselectedFontSize: 12.0,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore),
            label: '탐색',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.article_outlined),
            activeIcon: Icon(Icons.article),
            label: '게시판',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: '홈',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications_none),
            activeIcon: Icon(Icons.notifications),
            label: '알림',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '마이',
          ),
        ],
      ),
    );
  }
}
