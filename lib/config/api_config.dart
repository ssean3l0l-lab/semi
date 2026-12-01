import 'package:flutter/foundation.dart';

/// 백엔드 서버 주소 설정
///
/// - 웹 / iOS 시뮬레이터 / macOS: http://localhost:3000 (맥에서 npm run dev)
/// - 안드로이드 에뮬레이터: http://10.0.2.2:3000 (에뮬레이터에서 맥을 가리키는 주소)
/// - 다른 서버로 붙이고 싶을 때:
///   flutter run --dart-define=API_BASE_URL=http://3.27.59.33:3000
/// - AWS 서버가 웹 앱도 같이 제공할 때(build_web.sh)는 지금 열려 있는 주소로 요청:
///   flutter build web --dart-define=API_SAME_ORIGIN=true
class ApiConfig {
  static const String _override = String.fromEnvironment('API_BASE_URL');
  static const bool _sameOrigin = bool.fromEnvironment('API_SAME_ORIGIN');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (kIsWeb && _sameOrigin) return Uri.base.origin;
    if (kIsWeb) return 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  /// "/uploads/..." 같은 서버 경로를 전체 URL로 바꿔줌
  static String resolveUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$baseUrl$path';
  }
}
