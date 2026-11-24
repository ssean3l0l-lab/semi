class KoreanSearchUtils {
  KoreanSearchUtils._();

  static const List<String> _chosungList = [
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

  static bool _isChosungChar(int codeUnit) {
    return codeUnit >= 0x3131 && codeUnit <= 0x314E;
  }

  static bool _isHangulSyllable(int codeUnit) {
    return codeUnit >= 0xAC00 && codeUnit <= 0xD7A3;
  }

  static String _extractChosungChar(int codeUnit) {
    if (_isHangulSyllable(codeUnit)) {
      final index = (codeUnit - 0xAC00) ~/ 588;
      return _chosungList[index];
    }
    return String.fromCharCode(codeUnit).toLowerCase();
  }

  /// 문자열에서 한글 초성 추출 (영문/숫자는 소문자로 유지)
  static String extractChosung(String input) {
    final buffer = StringBuffer();
    for (final codeUnit in input.runes) {
      buffer.write(_extractChosungChar(codeUnit));
    }
    return buffer.toString();
  }

  /// 일반 텍스트 + 첫 글자 초성 및 연속 초성/혼합 검색 지원
  static bool matches(String target, String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return true;

    final normalizedTarget = target.toLowerCase();
    if (normalizedTarget.contains(normalizedQuery)) {
      return true;
    }

    final targetChosung = extractChosung(normalizedTarget);
    final queryChosung = extractChosung(normalizedQuery);
    if (!targetChosung.contains(queryChosung)) {
      return false;
    }

    // 혼합 입력(예: '디ㅍ') 검증
    final targetRunes = normalizedTarget.runes.toList();
    final queryRunes = normalizedQuery.runes.toList();
    if (queryRunes.length > targetRunes.length) return false;

    for (int i = 0; i <= targetRunes.length - queryRunes.length; i++) {
      bool matched = true;
      for (int j = 0; j < queryRunes.length; j++) {
        final tRune = targetRunes[i + j];
        final qRune = queryRunes[j];
        if (_isChosungChar(qRune)) {
          if (_extractChosungChar(tRune) != String.fromCharCode(qRune)) {
            matched = false;
            break;
          }
        } else if (tRune != qRune) {
          matched = false;
          break;
        }
      }
      if (matched) return true;
    }

    return false;
  }
}
