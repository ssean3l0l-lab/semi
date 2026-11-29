class KoreanSearchUtils {
  static const List<String> _choSung = [
    'ㄱ',
    'ㄲ',
    'ㄴ',
    'ㄷ',
    'ㄸ',
    'ㄹ',
    'ㅁ',
    'ㅂ',
    'ㅃ',
    'ㅅ',
    'ㅆ',
    'ㅇ',
    'ㅈ',
    'ㅉ',
    'ㅊ',
    'ㅋ',
    'ㅌ',
    'ㅍ',
    'ㅎ',
  ];

  static bool _isChoSungChar(String ch) {
    return _choSung.contains(ch);
  }

  /// 한글 음절을 초성으로 변환 (비한글은 소문자 유지)
  static String extractChoSung(String text) {
    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if (code >= 0xAC00 && code <= 0xD7A3) {
        final choIndex = (code - 0xAC00) ~/ (21 * 28);
        buffer.write(_choSung[choIndex]);
      } else {
        buffer.write(text[i].toLowerCase());
      }
    }
    return buffer.toString();
  }

  /// 일반 문자열 부분 일치 + 초성 검색
  static bool matches(String target, String query) {
    final normalizedTarget = target.trim().toLowerCase();
    final normalizedQuery = query.trim().toLowerCase();

    if (normalizedQuery.isEmpty) return true;
    if (normalizedTarget.isEmpty) return false;

    if (normalizedTarget.contains(normalizedQuery)) {
      return true;
    }

    final compactQuery = normalizedQuery.replaceAll(' ', '');
    final isPureChoSung =
        compactQuery.isNotEmpty && compactQuery.split('').every(_isChoSungChar);

    if (isPureChoSung) {
      final targetChoSung = extractChoSung(normalizedTarget)
          .replaceAll(' ', '');
      return targetChoSung.contains(compactQuery);
    }

    final compactTarget = normalizedTarget.replaceAll(' ', '');
    if (compactQuery.length > compactTarget.length) return false;

    for (
      int start = 0;
      start <= compactTarget.length - compactQuery.length;
      start++
    ) {
      bool allMatched = true;
      for (int offset = 0; offset < compactQuery.length; offset++) {
        final qChar = compactQuery[offset];
        final tChar = compactTarget[start + offset];
        if (_isChoSungChar(qChar)) {
          if (extractChoSung(tChar) != qChar) {
            allMatched = false;
            break;
          }
        } else if (tChar != qChar) {
          allMatched = false;
          break;
        }
      }
      if (allMatched) return true;
    }

    return false;
  }

  /// 리스트 항목의 지정된 문자열 필드들 중 하나라도 검색어(초성 포함)와 일치하면 필터링
  static List<T> filterByFields<T>(
    List<T> items,
    String query,
    List<String> Function(T item) fieldsSelector,
  ) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return items;
    return items.where((item) {
      final fields = fieldsSelector(item);
      return fields.any((field) => matches(field, trimmed));
    }).toList();
  }
}
