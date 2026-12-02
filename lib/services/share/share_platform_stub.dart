/// 웹이 아닌 곳에서는 아래 기능이 없음 → false (화면에서 링크 복사로 대신)
Future<bool> platformShare({
  required String title,
  required String text,
  required String url,
}) async => false;

void clearShareQueryFromUrl() {}

bool openExternal(String url, {bool newTab = true}) => false;

Future<void> kakaoPreload(String jsKey) async {}

Future<bool> kakaoShare({
  required String jsKey,
  required String title,
  required String description,
  required String imageUrl,
  required String url,
}) async => false;
