import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 브라우저 기본 공유 창(Web Share API) 열기
/// 폰 브라우저에서는 카카오톡·인스타그램·메시지 등을 고르는 창이 뜸.
/// 지원하지 않는 브라우저(대부분의 PC)거나 취소하면 false
Future<bool> platformShare({
  required String title,
  required String text,
  required String url,
}) async {
  try {
    final data = web.ShareData(title: title, text: text, url: url);
    final nav = web.window.navigator;
    if (!nav.canShare(data)) return false;
    await nav.share(data).toDart;
    return true;
  } catch (_) {
    return false; // 공유 창을 닫았거나 지원하지 않음
  }
}

/// 공유 링크(?share=...)로 들어온 뒤 주소창을 깔끔하게 (새로고침해도 다시 열리지 않게)
void clearShareQueryFromUrl() {
  try {
    final loc = web.window.location;
    web.window.history.replaceState(null, '', '${loc.pathname}${loc.hash}');
  } catch (_) {}
}
