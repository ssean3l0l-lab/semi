import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/api_config.dart';
import 'api_client.dart';
import 'share/share_platform_stub.dart'
    if (dart.library.js_interop) 'share/share_platform_web.dart';

/// 공유하기 (배너 · 동아리 게시판 글 · 동아리 소식)
///
/// 공유 창에서 고른 곳으로 바로 보냄
/// - 카카오톡: 카카오 공유 → 카톡이 열리고 친구/채팅방 선택 (서버 .env 의 KAKAO_JS_KEY 필요)
/// - 인스타그램: 인스타는 웹에서 링크를 바로 넣어 주는 기능이 없어서, 링크 복사 후 인스타 앱 열기
///   (https 주소면 폰 기본 공유 창이 떠서 그 안에서 인스타 선택 가능)
/// - Facebook · X: 각 사이트의 공유 화면, SMS: 문자 앱
/// - 링크는 `앱주소/?share=post&club=1&post=5` 모양 → 누르면 로그인 후 그 화면이 바로 열림
class ShareService {
  ShareService._();

  static String get _origin => kIsWeb ? Uri.base.origin : ApiConfig.baseUrl;

  /// 공유 링크 만들기
  static String link(Map<String, String> params) {
    return Uri.parse(_origin)
        .replace(path: '/', queryParameters: params)
        .toString();
  }

  /// 앱 안 이미지 경로 → 카카오가 가져갈 수 있는 전체 주소
  static String absoluteImage(String? path) {
    final p = (path ?? '').trim();
    if (p.startsWith('http')) return p;
    if (p.startsWith('/')) return '$_origin$p';
    if (p.startsWith('assets/')) return '$_origin/assets/$p';
    return '$_origin/assets/assets/images/logo-dforce.png';
  }

  // ───────── 카카오 JavaScript 키 (서버에서 받아 둠) ─────────
  static String? _kakaoKey;

  static Future<String> _loadKakaoKey() async {
    if (_kakaoKey != null) return _kakaoKey!;
    try {
      final res = asJsonMap(await ApiClient.instance.get('/api/config'));
      _kakaoKey = (res['kakaoJsKey'] ?? '').toString();
    } catch (_) {
      return '';
    }
    return _kakaoKey!;
  }

  /// 공유 창 띄우기
  static Future<void> share(
    BuildContext context, {
    required String title,
    required String url,
    String? message,
    String? imagePath,
  }) async {
    final text = message ?? '[신구대 동아리] $title';
    // 창이 뜨는 동안 카카오 준비 (버튼 누르면 바로 카톡이 열리도록)
    _loadKakaoKey().then(kakaoPreload).catchError((_) {});

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
      ),
      builder: (sheetContext) => _ShareSheet(
        url: url,
        onSelect: (target) {
          Navigator.pop(sheetContext);
          _shareTo(
            context,
            target,
            title: title,
            text: text,
            url: url,
            imageUrl: absoluteImage(imagePath),
          );
        },
      ),
    );
  }

  static Future<void> _copy(
    BuildContext context,
    String value,
    String msg,
  ) async {
    var copied = true;
    try {
      await Clipboard.setData(ClipboardData(text: value));
    } catch (_) {
      copied = false; // 브라우저가 복사를 막은 경우 → 링크를 직접 보여 줌
    }
    if (!context.mounted) return;
    if (!copied) msg = '복사가 안 돼서 링크를 보여 드려요: $value';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 3)),
      );
  }

  static Future<void> _shareTo(
    BuildContext context,
    _ShareTarget target, {
    required String title,
    required String text,
    required String url,
    required String imageUrl,
  }) async {
    final enc = Uri.encodeComponent;
    switch (target) {
      case _ShareTarget.kakao:
        final key = await _loadKakaoKey();
        final ok = await kakaoShare(
          jsKey: key,
          title: title,
          description: text,
          imageUrl: imageUrl,
          url: url,
        );
        if (ok || !context.mounted) return;
        // 카카오 키가 아직 없거나 실패 → 링크 복사 후 카톡 열기
        await _copy(context, '$text\n$url', '링크를 복사했어요. 카톡 채팅방에 붙여넣어 주세요.');
        openExternal('kakaotalk://launch', newTab: false);

      case _ShareTarget.instagram:
        if (await platformShare(title: title, text: text, url: url)) return;
        if (!context.mounted) return;
        await _copy(context, '$text\n$url', '링크를 복사했어요. 인스타 DM이나 스토리에 붙여넣어 주세요.');
        openExternal('instagram://app', newTab: false);

      case _ShareTarget.link:
        await _copy(context, url, '링크가 복사되었습니다.');

      case _ShareTarget.facebook:
        openExternal('https://www.facebook.com/sharer/sharer.php?u=${enc(url)}');

      case _ShareTarget.x:
        openExternal(
          'https://twitter.com/intent/tweet?text=${enc(text)}&url=${enc(url)}',
        );

      case _ShareTarget.sms:
        openExternal('sms:?&body=${enc('$text\n$url')}', newTab: false);
    }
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

enum _ShareTarget { instagram, kakao, link, facebook, x, sms }

/// 공유 창 (링크 복사 박스 + 인스타그램 · 카카오톡 · 링크 복사 · Facebook · X · SMS)
class _ShareSheet extends StatelessWidget {
  final String url;
  final ValueChanged<_ShareTarget> onSelect;

  const _ShareSheet({required this.url, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '공유',
                  style: TextStyle(
                    fontSize: 18.0,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF191919),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20, color: Color(0xFF757575)),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F7F7),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      url,
                      style: const TextStyle(fontSize: 13.0, color: Color(0xFF757575)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => onSelect(_ShareTarget.link),
                    child: const Text(
                      '링크 복사',
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF8CC63F),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24.0),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _icon(_ShareTarget.instagram, Icons.camera_alt, '인스타그램', const Color(0xFFE1306C)),
                  _icon(_ShareTarget.kakao, Icons.chat_bubble, '카카오톡', const Color(0xFFFFEB3B)),
                  _icon(_ShareTarget.link, Icons.link, '링크 복사', const Color(0xFF757575)),
                  _icon(_ShareTarget.facebook, Icons.facebook, 'Facebook', const Color(0xFF1877F2)),
                  _icon(_ShareTarget.x, Icons.close, 'X', const Color(0xFF000000)),
                  _icon(_ShareTarget.sms, Icons.message, 'SMS', const Color(0xFF4CAF50)),
                ],
              ),
            ),
            const SizedBox(height: 8.0),
          ],
        ),
      ),
    );
  }

  Widget _icon(_ShareTarget target, IconData icon, String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 16.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelect(target),
        child: Column(
          children: [
            Container(
              width: 52.0,
              height: 52.0,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24.0),
            ),
            const SizedBox(height: 8.0),
            Text(label, style: const TextStyle(fontSize: 11.0, color: Color(0xFF757575))),
          ],
        ),
      ),
    );
  }
}
