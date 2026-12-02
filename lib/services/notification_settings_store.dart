import 'api_client.dart';

/// 내 알림 설정을 미리 받아 두는 곳
/// - 로그인할 때 한 번 받아 두고, 알림 설정 화면은 여기 값을 바로 보여줌 (값이 바뀌는 모습이 안 보이게)
/// - 스위치를 바꾸면 여기와 서버에 같이 저장
class NotificationSettingsStore {
  NotificationSettingsStore._();

  /// key → 켜짐 여부 (아직 못 받았으면 null)
  static Map<String, bool>? cached;

  /// GET /api/notifications/settings
  static Future<Map<String, bool>> load() async {
    final list = asJsonList(
      await ApiClient.instance.get('/api/notifications/settings'),
    );
    cached = {
      for (final item in list)
        if (item['key'] != null) item['key'].toString(): item['enabled'] == true,
    };
    return cached!;
  }

  /// PUT /api/notifications/settings — 실패하면 예외
  static Future<void> save(String key, bool enabled) async {
    await ApiClient.instance.put(
      '/api/notifications/settings',
      body: {key: enabled},
    );
    (cached ??= {})[key] = enabled;
  }

  static void clear() => cached = null;
}
