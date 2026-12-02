// Gemini로 영수증 사진 읽기
// .env 의 GEMINI_API_KEY (Google AI Studio에서 발급) 필요. 모델은 GEMINI_MODEL 로 바꿀 수 있음
// 모델이 붐비면(503) 한 번 더 시도하고, 그래도 안 되면 다른 모델로 자동 전환
const { HttpError } = require('./http');

const API = 'https://generativelanguage.googleapis.com/v1beta/models';

const PROMPT = `너는 한국 대학교 동아리의 회계 담당자야. 이 영수증 사진을 보고 동아리 장부에 적을 정보를 뽑아 줘.
- transaction_date: 결제(거래) 날짜, YYYY-MM-DD. 연도가 안 보이면 올해로.
- amount: 최종 결제 금액(합계, 원 단위 정수). 할인 후 실제로 낸 금액.
- store_name: 가게(상호) 이름. 모르면 빈 문자열.
- items: 산 물건 이름들 (최대 5개, 짧게).
- title: 장부에 적을 한 줄 내용. "가게 이름 - 대표 품목 외 N건" 처럼 20자 안팎으로.
- is_receipt: 영수증 사진이 맞으면 true, 영수증이 아니거나 글자를 읽을 수 없으면 false.`;

// 답을 이 모양(JSON)으로만 받음
const SCHEMA = {
  type: 'OBJECT',
  properties: {
    is_receipt: { type: 'BOOLEAN' },
    transaction_date: { type: 'STRING' },
    amount: { type: 'INTEGER' },
    store_name: { type: 'STRING' },
    items: { type: 'ARRAY', items: { type: 'STRING' } },
    title: { type: 'STRING' },
  },
  required: ['is_receipt', 'transaction_date', 'amount', 'title'],
};

function isGeminiConfigured() {
  return !!process.env.GEMINI_API_KEY;
}

// 쓸 모델 순서: .env 의 GEMINI_MODEL → 기본 모델 → 가벼운 모델
// (한 모델이 붐비거나(503) 없어졌으면(404) 다음 모델로 자동으로 넘어감)
function modelList() {
  const list = [process.env.GEMINI_MODEL, 'gemini-flash-latest', 'gemini-flash-lite-latest', 'gemini-2.5-flash'];
  return [...new Set(list.filter(Boolean))];
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function callModel(model, body, timeoutMs) {
  const res = await fetch(`${API}/${encodeURIComponent(model)}:generateContent`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-goog-api-key': process.env.GEMINI_API_KEY },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(timeoutMs),
  });
  const data = await res.json().catch(() => ({}));
  return { res, data };
}

// base64 사진 → { transaction_date, amount, store_name, items, title }
async function scanReceipt({ base64, mimeType }) {
  if (!isGeminiConfigured()) {
    throw new HttpError(503, '영수증 AI가 아직 설정되지 않았어요. (서버 .env에 GEMINI_API_KEY 필요)');
  }
  const body = {
    contents: [{ parts: [{ inline_data: { mime_type: mimeType, data: base64 } }, { text: PROMPT }] }],
    generationConfig: { responseMimeType: 'application/json', responseSchema: SCHEMA, temperature: 0 },
  };

  let data = null;
  let lastStatus = 0;
  const deadline = Date.now() + 50000; // 전체 최대 50초 (앱은 70초까지 기다림)
  outer: for (const model of modelList()) {
    for (let attempt = 0; attempt < 2; attempt += 1) {
      const remain = deadline - Date.now();
      if (remain < 3000) break outer;
      let result;
      try {
        result = await callModel(model, body, Math.min(25000, remain));
      } catch (e) {
        console.error(`Gemini 요청 실패 (${model}):`, e.message);
        lastStatus = 0;
        continue;
      }
      const { res } = result;
      if (res.ok) {
        data = result.data;
        break outer;
      }
      lastStatus = res.status;
      console.error(`Gemini 오류 (${model}):`, res.status, JSON.stringify(result.data).slice(0, 300));
      if (res.status === 400 && /API key/i.test(result.data?.error?.message || '')) {
        throw new HttpError(503, 'Gemini API 키가 올바르지 않아요. 서버 설정을 확인해 주세요.');
      }
      if (res.status === 404) break; // 이 모델은 없음 → 다음 모델
      if ([429, 500, 503].includes(res.status)) {
        if (attempt === 0) await sleep(1500); // 잠깐 쉬고 한 번 더
        continue;
      }
      break; // 그 밖의 오류 → 다음 모델
    }
  }
  if (!data) {
    if (lastStatus === 503 || lastStatus === 429) {
      throw new HttpError(503, '영수증 AI가 지금 너무 바빠요. 1~2분 뒤에 다시 시도해 주세요.');
    }
    throw new HttpError(502, '영수증을 분석하지 못했어요. 잠시 후 다시 시도해 주세요.');
  }

  const text = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') || '';
  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch {
    console.error('Gemini 응답 해석 실패:', text.slice(0, 300));
    throw new HttpError(502, '영수증을 읽지 못했어요. 더 선명하게 다시 찍어 주세요.');
  }
  if (parsed.is_receipt === false) {
    throw new HttpError(422, '영수증을 알아볼 수 없어요. 영수증 전체가 선명하게 나오도록 다시 찍어 주세요.');
  }

  const date = /^\d{4}-\d{2}-\d{2}$/.test(parsed.transaction_date || '') ? parsed.transaction_date : null;
  const amount = Math.abs(Math.round(Number(parsed.amount) || 0));
  const items = Array.isArray(parsed.items) ? parsed.items.map(String).slice(0, 5) : [];
  const store = String(parsed.store_name || '').trim();
  const title = String(parsed.title || '').trim().slice(0, 60) || [store, items[0]].filter(Boolean).join(' - ') || '영수증 지출';
  return { transaction_date: date, amount, store_name: store, items, title };
}

module.exports = { scanReceipt, isGeminiConfigured };
