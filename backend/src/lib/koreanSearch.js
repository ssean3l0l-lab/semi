// 한글 검색 도우미 — 부분 일치 + 초성 검색 ("ㄱㅅ" → "간식비")
// 팀 화면의 korean_search_utils.dart 와 같은 규칙
const CHO = ['ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', 'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ'];

function extractChosung(text) {
  let out = '';
  for (const ch of String(text)) {
    const code = ch.codePointAt(0);
    out += code >= 0xac00 && code <= 0xd7a3 ? CHO[Math.floor((code - 0xac00) / (21 * 28))] : ch.toLowerCase();
  }
  return out;
}

function matchesKeyword(source, keyword) {
  const src = String(source ?? '').toLowerCase().replace(/\s/g, '');
  const q = String(keyword ?? '').toLowerCase().replace(/\s/g, '');
  if (!q) return true;
  if (src.includes(q)) return true;
  return extractChosung(src).includes(q);
}

module.exports = { extractChosung, matchesKeyword };
