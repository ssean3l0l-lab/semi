-- 학교 이메일(@g.shingu.ac.kr) 인증코드 로그인

-- 회원: 학교 메일 추가, 비밀번호는 더 이상 필수 아님
ALTER TABLE "users" ADD COLUMN "email" TEXT,
ALTER COLUMN "password_hash" DROP NOT NULL;

CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- 이메일 인증코드
CREATE TABLE "email_verifications" (
    "id" SERIAL NOT NULL,
    "email" TEXT NOT NULL,
    "code_hash" TEXT NOT NULL,
    "expires_at" TIMESTAMP(3) NOT NULL,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "used_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "email_verifications_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "email_verifications_email_created_at_idx" ON "email_verifications"("email", "created_at");
