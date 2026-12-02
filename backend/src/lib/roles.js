// 동아리 직책 — DB에는 영어 코드, 화면에는 한글 이름 (팀 화면 ClubRoleOptions 와 같은 순서)
const ROLES = [
  { code: 'PRESIDENT', label: '회장' },
  { code: 'VICE_PRESIDENT', label: '부회장' },
  { code: 'TREASURER', label: '총무' },
  { code: 'PLANNING_HEAD', label: '기획부장' },
  { code: 'PR_HEAD', label: '홍보 부장' },
  { code: 'MANAGEMENT_HEAD', label: '관리 부장' },
  { code: 'MEMBER', label: '부원' },
];

const ORDER = new Map(ROLES.map((r, i) => [r.code, i]));
const LABEL = new Map(ROLES.map((r) => [r.code, r.label]));
const BY_LABEL = new Map(ROLES.map((r) => [r.label.replace(/\s/g, ''), r.code]));

// "PRESIDENT" / "회장" / "홍보부장" 모두 코드로 바꿈. 모르는 값이면 null
function toRoleCode(value) {
  if (value === undefined || value === null) return null;
  const raw = String(value).trim();
  if (LABEL.has(raw.toUpperCase())) return raw.toUpperCase();
  if (raw === '회원') return 'MEMBER';
  return BY_LABEL.get(raw.replace(/\s/g, '')) ?? null;
}

const roleLabel = (code) => LABEL.get(code) ?? '부원';
const roleOrder = (code) => ORDER.get(code) ?? ROLES.length;

module.exports = { ROLES, toRoleCode, roleLabel, roleOrder };
