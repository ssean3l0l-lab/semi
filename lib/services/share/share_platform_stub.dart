/// (웹이 아닌 곳) 기본 공유 창 없음 → false (링크 복사로 대신)
Future<bool> platformShare({
  required String title,
  required String text,
  required String url,
}) async => false;

/// (웹이 아닌 곳) 주소창이 없으니 할 일 없음
void clearShareQueryFromUrl() {}
