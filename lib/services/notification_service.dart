import 'dart:async';

import 'package:flutter/material.dart';

import '../screens/common/club_join_manage_screen.dart';
import '../screens/common/my_clubs_screen.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'club_repository.dart';

/// 새 알림 확인 (알림 탭 빨간 점 + 앱 안 팝업)
///
/// 메인 화면이 떠 있는 동안 20초마다 GET /api/notifications/unread 로 확인.
/// 새 알림이 생기면 [onNewNotification] 으로 알려 줌 → 메인 화면이 위쪽에 팝업을 띄움.
class NotificationService extends ChangeNotifier {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _interval = Duration(seconds: 20);

  int unreadCount = 0;
  int? _lastSeenId;
  Timer? _timer;

  /// 새 알림이 왔을 때 (메인 화면이 연결)
  void Function(Map<String, dynamic> notification)? onNewNotification;

  void start() {
    _timer?.cancel();
    _lastSeenId = null; // 처음 확인할 때는 팝업 없이 기준만 잡음
    check();
    _timer = Timer.periodic(_interval, (_) => check());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> check() async {
    try {
      final data = asJsonMap(
        await ApiClient.instance.get('/api/notifications/unread'),
      );
      final count = data['unreadCount'] as int? ?? 0;
      final latest = data['latest'] is Map
          ? Map<String, dynamic>.from(data['latest'] as Map)
          : null;
      final latestId = latest?['notificationId'] as int?;

      final isNew =
          _lastSeenId != null &&
          latestId != null &&
          latestId > _lastSeenId! &&
          latest?['isRead'] != true;
      if (latestId != null) _lastSeenId = latestId;
      _lastSeenId ??= 0;

      if (count != unreadCount) {
        unreadCount = count;
        notifyListeners();
      }
      if (isNew) onNewNotification?.call(latest!);
    } catch (_) {
      // 로그아웃 상태거나 네트워크 문제 → 다음 확인 때 다시
    }
  }

  /// 알림 탭을 열어 모두 읽음 처리했을 때
  void markAllRead() {
    if (unreadCount == 0) return;
    unreadCount = 0;
    notifyListeners();
  }

  /// 알림을 눌렀을 때 관련 화면 열기 (지금은 '새 지원서' → 가입 신청 관리)
  static Future<void> open(
    BuildContext context,
    Map<String, dynamic> notification,
  ) async {
    if (notification['type'] != '새 지원서') return;
    if (!AuthService.instance.isLoggedIn) return;

    // 제목 "<동아리 이름> 새 지원서가 도착했어요" 에서 동아리 이름 꺼내기
    final title = notification['title']?.toString() ?? '';
    final match = RegExp(r'<(.+?)>').firstMatch(title);
    final clubName = match?.group(1)?.trim();
    if (clubName == null) return;

    Map<String, dynamic>? findClub() {
      for (final c in MyClubsScreen.joinedClubs) {
        if (c['isPresident'] == true &&
            c['clubName']?.toString().trim() == clubName) {
          return Map<String, dynamic>.from(c);
        }
      }
      return null;
    }

    var club = findClub();
    if (club == null) {
      try {
        await ClubRepository.instance.refreshJoinedClubs();
      } catch (_) {}
      club = findClub();
    }
    if (club == null || !context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClubJoinManageScreen(
          clubId: club!['clubId'] as int,
          clubName: clubName,
          clubLogo: (club['logo'] ?? '').toString().isNotEmpty
              ? club['logo'].toString()
              : 'assets/images/logo.png',
          isPresident: true,
        ),
      ),
    );
  }
}
