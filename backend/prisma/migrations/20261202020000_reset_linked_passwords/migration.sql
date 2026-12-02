-- 비밀번호 로그인 도입 전에 학교 메일과 연결된 계정은 seed 비밀번호(1234)가 남아 있으므로 지움
-- (이 계정들은 "비밀번호 찾기"로 메일 인증 후 새 비밀번호를 만들면 됨)
UPDATE "users" SET "password_hash" = NULL WHERE "email" IS NOT NULL;
