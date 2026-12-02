import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// 브라우저 기본 공유 창(Web Share API). https 주소에서만 동작
/// 지원하지 않거나 취소하면 false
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
    return false;
  }
}

/// 공유 링크(?share=...)로 들어온 뒤 주소창을 깔끔하게 (새로고침해도 다시 열리지 않게)
void clearShareQueryFromUrl() {
  try {
    final loc = web.window.location;
    web.window.history.replaceState(null, '', '${loc.pathname}${loc.hash}');
  } catch (_) {}
}

/// 주소 열기. newTab=false 면 현재 창에서 이동 (kakaotalk:// 같은 앱 주소용)
bool openExternal(String url, {bool newTab = true}) {
  try {
    if (newTab) {
      web.window.open(url, '_blank');
    } else {
      web.window.location.href = url;
    }
    return true;
  } catch (_) {
    return false;
  }
}

// ───────── 카카오톡 공유 (Kakao JavaScript SDK) ─────────

const _kakaoSdkUrl = 'https://t1.kakaocdn.net/kakao_js_sdk/2.7.4/kakao.min.js';
Future<void>? _kakaoLoading;

JSObject? get _kakao {
  final k = globalContext.getProperty<JSAny?>('Kakao'.toJS);
  return k.isDefinedAndNotNull ? k as JSObject : null;
}

/// 공유 창을 열 때 미리 SDK를 불러 둠 (버튼 누르자마자 카톡이 뜨도록)
Future<void> kakaoPreload(String jsKey) {
  if (jsKey.isEmpty) return Future.value();
  final loading = _kakaoLoading ??= _loadKakao(jsKey);
  return loading.catchError((Object e) {
    _kakaoLoading = null; // 다음에 다시 시도
    throw e;
  });
}

Future<void> _loadKakao(String jsKey) async {
  if (_kakao == null) {
    final script = web.HTMLScriptElement()
      ..src = _kakaoSdkUrl
      ..async = true;
    final done = Completer<void>();
    void onLoad(web.Event _) {
      if (!done.isCompleted) done.complete();
    }

    void onError(web.Event _) {
      if (!done.isCompleted) done.completeError(StateError('kakao sdk'));
    }

    script.addEventListener('load', onLoad.toJS);
    script.addEventListener('error', onError.toJS);
    web.document.head!.appendChild(script);
    await done.future.timeout(const Duration(seconds: 10));
  }
  final k = _kakao;
  if (k == null) throw StateError('kakao sdk');
  final inited = k.callMethod<JSAny?>('isInitialized'.toJS).dartify();
  if (inited == true) return;
  k.callMethod<JSAny?>('init'.toJS, jsKey.toJS);
}

/// 카카오톡 친구/채팅방 고르는 화면 열기 (실패하면 false)
Future<bool> kakaoShare({
  required String jsKey,
  required String title,
  required String description,
  required String imageUrl,
  required String url,
}) async {
  if (jsKey.isEmpty) return false;
  try {
    await kakaoPreload(jsKey);
    final share = _kakao?.getProperty<JSAny?>('Share'.toJS);
    if (share == null || !share.isDefinedAndNotNull) return false;
    final link = {'mobileWebUrl': url, 'webUrl': url};
    (share as JSObject).callMethod<JSAny?>(
      'sendDefault'.toJS,
      {
        'objectType': 'feed',
        'content': {
          'title': title,
          'description': description,
          'imageUrl': imageUrl,
          'link': link,
        },
        'buttons': [
          {'title': '앱에서 보기', 'link': link},
        ],
      }.jsify(),
    );
    return true;
  } catch (_) {
    return false;
  }
}
