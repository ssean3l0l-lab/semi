-- 팀원 화면(부원 관리, 회비 관리, 장부, 게시판 즐겨찾기, 답글) 기능을 위한 변경

-- ───── 회비(dues): 부원 1명의 한 달 회비 = 1줄, 납부 여부 저장 ─────
ALTER TABLE "dues" ADD COLUMN "fee_year" INTEGER,
ADD COLUMN "fee_month" INTEGER,
ADD COLUMN "is_paid" BOOLEAN NOT NULL DEFAULT true,
ALTER COLUMN "paid_at" DROP NOT NULL,
ALTER COLUMN "paid_at" DROP DEFAULT;

-- 기존 납부 기록은 납부일(한국 시간) 기준 연/월로 채움
UPDATE "dues"
SET "fee_year" = EXTRACT(YEAR FROM ("paid_at" AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Seoul'))::INTEGER,
    "fee_month" = EXTRACT(MONTH FROM ("paid_at" AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Seoul'))::INTEGER;

-- 같은 사람이 같은 달에 두 번 기록된 경우 먼저 기록된 것만 남김
DELETE FROM "dues" a USING "dues" b
WHERE a."club_id" = b."club_id" AND a."user_id" = b."user_id"
  AND a."fee_year" = b."fee_year" AND a."fee_month" = b."fee_month"
  AND a."id" > b."id";

ALTER TABLE "dues" ALTER COLUMN "fee_year" SET NOT NULL,
ALTER COLUMN "fee_month" SET NOT NULL;

CREATE UNIQUE INDEX "dues_club_id_user_id_fee_year_fee_month_key" ON "dues"("club_id", "user_id", "fee_year", "fee_month");

-- ───── 장부(account_books): 기록한 사람 ─────
ALTER TABLE "account_books" ADD COLUMN "created_by" INTEGER;

ALTER TABLE "account_books" ADD CONSTRAINT "account_books_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- ───── 게시판 댓글: 답글 + 삭제 표시 ─────
ALTER TABLE "comments" ADD COLUMN "is_deleted" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN "parent_id" INTEGER;

ALTER TABLE "comments" ADD CONSTRAINT "comments_parent_id_fkey" FOREIGN KEY ("parent_id") REFERENCES "comments"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- ───── 소식 댓글: 익명 + 답글 + 삭제 표시 ─────
ALTER TABLE "news_comments" ADD COLUMN "is_anonymous" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN "is_deleted" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN "parent_id" INTEGER;

ALTER TABLE "news_comments" ADD CONSTRAINT "news_comments_parent_id_fkey" FOREIGN KEY ("parent_id") REFERENCES "news_comments"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- ───── 게시판 즐겨찾기 ─────
CREATE TABLE "board_favorites" (
    "id" SERIAL NOT NULL,
    "board_name" TEXT NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "user_id" INTEGER NOT NULL,
    "club_id" INTEGER NOT NULL,

    CONSTRAINT "board_favorites_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "board_favorites_user_id_club_id_board_name_key" ON "board_favorites"("user_id", "club_id", "board_name");

ALTER TABLE "board_favorites" ADD CONSTRAINT "board_favorites_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "board_favorites" ADD CONSTRAINT "board_favorites_club_id_fkey" FOREIGN KEY ("club_id") REFERENCES "club"("club_id") ON DELETE CASCADE ON UPDATE CASCADE;
