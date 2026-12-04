import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/common/explore_screen.dart';
import 'screens/common/board_screen.dart';
import 'screens/common/home_screen.dart';
import 'screens/common/notification_screen.dart';
import 'screens/common/my_page_screen.dart';
import 'screens/common/onboarding_screen.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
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
    // 새 알림 확인 시작 (알림 탭 빨간 점 + 위쪽 팝업)
    NotificationService.instance
      ..onNewNotification = _showNotificationPopup
      ..addListener(_onUnreadChanged)
      ..start();
  }

  @override
  void dispose() {
    NotificationService.instance
      ..removeListener(_onUnreadChanged)
      ..onNewNotification = null
      ..stop();
    _popupTimer?.cancel();
    _popup?.remove();
    super.dispose();
  }

  void _onUnreadChanged() {
    if (mounted) setState(() {});
  }

  OverlayEntry? _popup;
  Timer? _popupTimer;

  /// 화면 위쪽에 잠깐 뜨는 알림 팝업 (누르면 관련 화면, 아니면 4초 뒤 사라짐)
  void _showNotificationPopup(Map<String, dynamic> n) {
    if (!mounted) return;
    _popupTimer?.cancel();
    _popup?.remove();

    void close() {
      _popupTimer?.cancel();
      _popup?.remove();
      _popup = null;
    }

    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 12,
        left: 16,
        right: 16,
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              close();
              if (n['type'] == '새 지원서') {
                NotificationService.open(context, n);
              } else {
                setState(() => _selectedIndex = 3); // 알림 탭으로
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEF7E1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_active,
                      color: Color(0xFF8CC63F),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n['title']?.toString() ?? '새 알림',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF191919),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          n['content']?.toString() ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF757575),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    color: const Color(0xFF9E9E9E),
                    onPressed: close,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    _popup = entry;
    Overlay.of(context).insert(entry);
    _popupTimer = Timer(const Duration(seconds: 4), close);
  }

  /// 알림 탭 아이콘 (안 읽은 알림이 있으면 빨간 숫자)
  Widget _notificationIcon(IconData icon) {
    final count = NotificationService.instance.unreadCount;
    return Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      child: Icon(icon),
    );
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
          if (index != 3) NotificationService.instance.check();
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF8CC63F),
        unselectedItemColor: const Color(0xFFBDBDBD),
        selectedFontSize: 12.0,
        unselectedFontSize: 12.0,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore),
            label: '탐색',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.article_outlined),
            activeIcon: Icon(Icons.article),
            label: '게시판',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: '홈',
          ),
          BottomNavigationBarItem(
            icon: _notificationIcon(Icons.notifications_none),
            activeIcon: _notificationIcon(Icons.notifications),
            label: '알림',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '마이',
          ),
        ],
      ),
    );
  }
}
