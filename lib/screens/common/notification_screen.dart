import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/notification_service.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/notifications — 내 알림 (최신순). 열어 보면 모두 읽음 처리
  Future<void> _load() async {
    try {
      final data = asJsonMap(await ApiClient.instance.get('/api/notifications'));
      if (!mounted) return;
      setState(() {
        _notifications = asJsonList(data['notifications']);
        _loading = false;
        _error = null;
      });
      if ((data['unreadCount'] as int? ?? 0) > 0) {
        ApiClient.instance.patch('/api/notifications/read-all').ignore();
      }
      NotificationService.instance.markAllRead(); // 알림 탭 빨간 점 끄기
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifications = _notifications;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 20.0,
        title: const Text(
          '알림',
          style: TextStyle(
            color: Color(0xFF191919),
            fontWeight: FontWeight.w800,
            fontSize: 22.0,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF8CC63F)),
            )
          : RefreshIndicator(
              color: const Color(0xFF8CC63F),
              onRefresh: _load,
              child: notifications.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 160.0),
                        Center(
                          child: Text(
                            _error ?? '아직 받은 알림이 없어요.',
                            style: const TextStyle(
                              fontSize: 14.0,
                              color: Color(0xFF9E9E9E),
                            ),
                          ),
                        ),
                      ],
                    )
                  : _buildList(notifications),
            ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> notifications) {
    return ListView.separated(
        itemCount: notifications.length,
        separatorBuilder: (BuildContext context, int index) {
          return const Divider(
            height: 1.0,
            thickness: 1.0,
            color: Color(0xFFF5F5F5),
          );
        },
        itemBuilder: (BuildContext context, int index) {
          final notification = notifications[index];

          return InkWell(
            // '새 지원서' 알림은 누르면 가입 신청 관리 화면으로
            onTap: notification['type'] == '새 지원서'
                ? () => NotificationService.open(context, notification)
                : null,
            child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 16.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      notification['type']?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 12.0,
                        color: Color(0xFF9E9E9E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      notification['time']?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 12.0,
                        color: Color(0xFF9E9E9E),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8.0),
                Text(
                  notification['title']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 15.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 6.0),
                Text(
                  notification['content']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 13.0,
                    color: Color(0xFF757575),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          );
        },
      );
  }
}
