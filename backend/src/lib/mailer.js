// 메일 보내기 (Gmail SMTP + nodemailer)
// .env 에 SMTP_USER(보내는 Gmail 주소)와 SMTP_PASS(Gmail 앱 비밀번호 16자리)를 넣으면 실제로 발송
// 설정이 없으면 메일 대신 서버 로그에 내용을 찍음 (개발용)
let transporter = null;

function isMailConfigured() {
  return !!(process.env.SMTP_USER && process.env.SMTP_PASS);
}

function getTransporter() {
  if (!transporter) {
    const nodemailer = require('nodemailer');
    transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST || 'smtp.gmail.com',
      port: Number(process.env.SMTP_PORT) || 465,
      secure: (Number(process.env.SMTP_PORT) || 465) === 465,
      auth: {
        user: process.env.SMTP_USER,
        pass: String(process.env.SMTP_PASS).replace(/\s/g, ''), // 앱 비밀번호의 띄어쓰기는 빼고
      },
    });
  }
  return transporter;
}

// 반환: { delivered: true } 실제 발송 / { delivered: false } 로그로만 출력
async function sendMail({ to, subject, text, html }) {
  if (!isMailConfigured()) {
    console.log(`\n📧 [메일 설정 없음 — 개발 모드] 받는 사람: ${to}\n제목: ${subject}\n${text}\n`);
    return { delivered: false };
  }
  const from = process.env.MAIL_FROM || `신구대 동아리 앱 <${process.env.SMTP_USER}>`;
  await getTransporter().sendMail({ from, to, subject, text, html });
  return { delivered: true };
}

module.exports = { sendMail, isMailConfigured };
