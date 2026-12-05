require('dotenv').config();
const path = require('path');
const fs = require('fs');
const express = require('express');
const cors = require('cors');

const { HttpError } = require('./lib/http');
const authRoutes = require('./routes/auth');
const userRoutes = require('./routes/users');
const homeRoutes = require('./routes/home');
const clubRoutes = require('./routes/clubs');
const applicationRoutes = require('./routes/applications');
const postRoutes = require('./routes/posts');
const news = require('./routes/news');
const notificationRoutes = require('./routes/notifications');
const clubRequestRoutes = require('./routes/clubRequests');
const surveyRoutes = require('./routes/survey');
const uploads = require('./routes/uploads');
const manageRoutes = require('./routes/manage');

if (!process.env.JWT_SECRET) {
  console.error('❌ .env 파일에 JWT_SECRET 이 없습니다. .env.example 을 복사해서 .env 를 만들어 주세요.');
  process.exit(1);
}

const app = express();
// Nginx 같은 프록시 뒤에서 실행될 때 실제 접속자 IP를 쓰도록 (인증코드 요청 횟수 제한에 필요)
app.set('trust proxy', 'loopback');
app.use(cors());
app.use(express.json({ limit: '12mb' })); // 영수증 사진(base64)도 받을 수 있게

// 업로드한 사진/파일 제공: GET /uploads/파일명
app.use('/uploads', express.static(uploads.UPLOAD_DIR));

// Flutter 웹 앱 화면 제공 (backend/public 에 flutter build web 결과를 넣으면 됨)
// → 서버 하나로 http://서버주소:3000 에서 앱과 API를 같이 제공
// 앱 코드(main.dart.js 등)를 gzip으로 압축해서 보냄 → 처음 접속할 때 받는 양이 1/3~1/4로 줄어듦
// (한 번 압축한 결과는 파일이 바뀔 때까지 메모리에 보관)
function gzipWebFiles(root) {
  const zlib = require('zlib');
  const cache = new Map();
  const COMPRESSIBLE = /\.(js|mjs|json|html|css|wasm|svg|ttf|otf)$/;
  return (req, res, next) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') return next();
    if (!/\bgzip\b/.test(req.headers['accept-encoding'] || '')) return next();
    let rel;
    try {
      rel = decodeURIComponent(req.path === '/' ? '/index.html' : req.path);
    } catch {
      return next();
    }
    if (!COMPRESSIBLE.test(rel)) return next();
    const file = path.join(root, rel);
    if (!file.startsWith(root + path.sep)) return next();
    fs.stat(file, (err, st) => {
      if (err || !st.isFile()) return next();
      let c = cache.get(file);
      if (!c || c.mtimeMs !== st.mtimeMs || c.size !== st.size) {
        try {
          c = {
            mtimeMs: st.mtimeMs,
            size: st.size,
            buf: zlib.gzipSync(fs.readFileSync(file), { level: 9 }),
            etag: `"gz-${st.size.toString(36)}-${Math.round(st.mtimeMs).toString(36)}"`,
          };
        } catch {
          return next();
        }
        cache.set(file, c);
      }
      res.setHeader('Vary', 'Accept-Encoding');
      res.setHeader('ETag', c.etag);
      res.setHeader('Cache-Control', 'no-cache'); // 매번 바뀐 게 있는지만 확인 (안 바뀌었으면 304로 바로 끝)
      if (req.headers['if-none-match'] === c.etag) return res.status(304).end();
      res.type(path.extname(file));
      res.setHeader('Content-Encoding', 'gzip');
      res.setHeader('Content-Length', c.buf.length);
      if (req.method === 'HEAD') return res.end();
      res.end(c.buf);
    });
  };
}

const WEB_DIR = path.join(__dirname, '..', 'public');
if (fs.existsSync(path.join(WEB_DIR, 'index.html'))) {
  app.use(gzipWebFiles(WEB_DIR));
  app.use(
    express.static(WEB_DIR, {
      setHeaders(res, filePath) {
        // 사진·폰트는 하루 동안 폰에 저장해 두고 다시 받지 않음 (앱 코드 파일은 매번 바뀐 게 있는지만 확인)
        if (/[\\/]assets[\\/]/.test(filePath) && !/\.(json|js)$/.test(filePath)) {
          res.setHeader('Cache-Control', 'public, max-age=86400');
        }
      },
    }),
  );
  console.log('Flutter 웹 앱 제공 중: /');
}

// 서버가 살아있는지 확인용
app.get('/health', (req, res) => res.json({ ok: true }));

// 앱에서 쓰는 공개 설정 (카카오 JavaScript 키는 원래 웹페이지에 공개되는 값)
app.get('/api/config', (req, res) =>
  res.json({ kakaoJsKey: process.env.KAKAO_JS_KEY || '' }),
);

// ───── API ─────
app.use('/api/auth', authRoutes);
app.use('/api/users', userRoutes);
app.use('/api', homeRoutes); // /api/banners, /api/faqs
app.use('/api/clubs', clubRoutes);
app.use('/api/clubs/:clubId', postRoutes); // 게시판
app.use('/api/clubs/:clubId', news.router); // 소식 피드
app.use('/api/clubs/:clubId', manageRoutes); // 모집 공고 / 회비 / 장부
app.use('/api/news', news.feedRouter);
app.use('/api', applicationRoutes); // /api/clubs/:clubId/applications, /api/applications/...
app.use('/api/notifications', notificationRoutes);
app.use('/api/club-requests', clubRequestRoutes);
app.use('/api/survey', surveyRoutes);
app.use('/api/uploads', uploads.router);

// 없는 주소
app.use((req, res) => res.status(404).json({ message: `없는 API입니다: ${req.method} ${req.path}` }));

// 에러 처리 — 앱에서는 항상 { message } 로 받으면 됨
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err instanceof HttpError) return res.status(err.status).json({ message: err.message });
  if (err.name === 'MulterError') {
    const msg = err.code === 'LIMIT_FILE_SIZE' ? '파일은 10MB까지 올릴 수 있어요.' : `업로드 오류: ${err.message}`;
    return res.status(400).json({ message: msg });
  }
  if (err.type === 'entity.parse.failed') return res.status(400).json({ message: 'JSON 형식이 올바르지 않습니다.' });
  if (err.code === 'P2002') return res.status(409).json({ message: '이미 존재하는 데이터입니다.' });
  if (err.code === 'P2025') return res.status(404).json({ message: '데이터를 찾을 수 없습니다.' });
  console.error(err);
  res.status(500).json({ message: '서버 오류가 발생했습니다.' });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, '0.0.0.0', () => console.log(`서버 실행: http://localhost:${PORT}`));
