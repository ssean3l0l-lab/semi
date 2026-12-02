import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/api_config.dart';
import 'share/share_platform_stub.dart'
    if (dart.library.js_interop) 'share/share_platform_web.dart';

/// 공유하기 (배너 · 동아리 게시판 글 · 동아리 소식)
///
/// - 폰: 기본 공유 창 → 카카오톡, 인스타그램 DM, 메시지 등 선택
/// - PC 등 공유 창이 없는 곳: 링크를 복사하고 안내
/// - 링크는 `앱주소/?share=post&club=1&post=5` 모양 → 받은 사람이 누르면 로그인 후 그 화면이 바로 열림
class ShareService {
  ShareService._();

  /// 공유 링크 만들기
  static String link(Map<String, String> params) {
    final base = kIsWeb ? Uri.base.origin : ApiConfig.baseUrl;
    return Uri.parse(base).replace(path: '/', queryParameters: params).toString();
  }

  static Future<void> share(
    BuildContext context, {
    required String title,
    required String url,
    String? message,
  }) async {
    final text = message ?? '[신구대 동아리] $title';
    final shared = await platformShare(title: title, text: text, url: url);
    if (shared || !context.mounted) return;

    await Clipboard.setData(ClipboardData(text: '$text\n$url'));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('링크를 복사했어요. 카카오톡이나 인스타그램에 붙여넣어 공유해 주세요.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  // ───────── 공유 링크로 들어온 경우 ─────────

  /// 앱을 열 때 주소에 있던 공유 정보 (예: {share: post, club: 1, post: 5})
  static Map<String, String>? pending;

  /// 앱 시작 시 한 번: 주소에서 공유 정보를 꺼내 둠 (로그인 후 열기 위해)
  static void captureFromUrl() {
    if (!kIsWeb) return;
    final params = Uri.base.queryParameters;
    if (params['share'] == null) return;
    pending = Map<String, String>.from(params);
    clearShareQueryFromUrl();
  }

  /// 꺼내 둔 공유 정보를 한 번만 가져감
  static Map<String, String>? takePending() {
    final p = pending;
    pending = null;
    return p;
  }
}
