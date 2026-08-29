/**
 * Confirms the visual judge is wired up, without printing the key.
 *
 * Sends two tiny generated images to the configured model and reports what
 * comes back. This is the one thing unit tests cannot cover, because it is the
 * live round trip: real key, real model id, real safety filters, real schema.
 *
 * Usage:  node tools/check-judge.mjs
 */

import { readFileSync } from 'node:fs';
import { deflateSync } from 'node:zlib';

const MODEL = process.env.GEMINI_MODEL ?? 'gemini-3.5-flash-lite';

function readKey() {
  if (process.env.VITE_GEMINI_API_KEY) return process.env.VITE_GEMINI_API_KEY.trim();
  try {
    const line = readFileSync('.env.local', 'utf8')
      .split('\n')
      .find((row) => row.startsWith('VITE_GEMINI_API_KEY='));
    return line ? line.slice('VITE_GEMINI_API_KEY='.length).trim() : '';
  } catch {
    return '';
  }
}

/** A 2x2 solid-colour PNG, built by hand so the probe needs no image library. */
function tinyPng(r, g, b) {
  const crcTable = Array.from({ length: 256 }, (_, n) => {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    return c >>> 0;
  });
  const crc = (buf) => {
    let c = 0xffffffff;
    for (const byte of buf) c = crcTable[(c ^ byte) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
  };
  const chunk = (type, data) => {
    const len = Buffer.alloc(4);
    len.writeUInt32BE(data.length);
    const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
    const sum = Buffer.alloc(4);
    sum.writeUInt32BE(crc(body));
    return Buffer.concat([len, body, sum]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(2, 0);
  ihdr.writeUInt32BE(2, 4);
  ihdr[8] = 8;
  ihdr[9] = 2; // truecolour
  const row = Buffer.from([0, r, g, b, r, g, b]);
  const raw = Buffer.concat([row, row]);
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr),
    chunk('IDAT', deflateSync(raw)),
    chunk('IEND', Buffer.alloc(0)),
  ]).toString('base64');
}

const key = readKey();
if (key === '') {
  console.error('No VITE_GEMINI_API_KEY found in .env.local or the environment.');
  console.error('Create .env.local from .env.example and put your key in it.');
  process.exit(1);
}

console.log(`key: found (${String(key.length)} chars, not printed)`);
console.log(`model: ${MODEL}`);

const body = {
  contents: [
    {
      role: 'user',
      parts: [
        {
          text: 'Compare these two images. Judge only: overall redness. Reply with the schema.',
        },
        { inlineData: { mimeType: 'image/png', data: tinyPng(200, 120, 110) } },
        { inlineData: { mimeType: 'image/png', data: tinyPng(205, 160, 150) } },
      ],
    },
  ],
  generationConfig: {
    responseMimeType: 'application/json',
    responseSchema: {
      type: 'object',
      properties: {
        direction: { type: 'string', enum: ['improved', 'worse', 'unchanged', 'unclear'] },
        magnitude: { type: 'string', enum: ['slight', 'noticeable', 'major', 'none'] },
        confidence: { type: 'number' },
        evidence: { type: 'array', items: { type: 'string' } },
        confounds: { type: 'array', items: { type: 'string' } },
      },
      required: ['direction', 'magnitude', 'confidence', 'evidence', 'confounds'],
    },
    temperature: 0,
  },
};

const RETRYABLE = new Set([429, 500, 502, 503, 504]);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const started = Date.now();
let response;
for (let attempt = 1; attempt <= 4; attempt += 1) {
  response = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key },
      body: JSON.stringify(body),
    },
  );
  if (response.ok || !RETRYABLE.has(response.status) || attempt === 4) break;
  console.log(`  attempt ${String(attempt)}: HTTP ${String(response.status)}, retrying...`);
  await sleep(400 * 2 ** (attempt - 1));
}

if (!response.ok) {
  const detail = await response.text().catch(() => '');
  console.error(`\nFAILED (HTTP ${String(response.status)})`);
  // The key can appear in echoed request URLs, so only the message is shown.
  console.error(detail.replace(key, '<redacted>').slice(0, 600));
  process.exit(1);
}

const payload = await response.json();
const text = payload.candidates?.[0]?.content?.parts?.map((p) => p.text ?? '').join('') ?? '';
const usage = payload.usageMetadata ?? {};

console.log(`\nOK in ${String(Date.now() - started)} ms`);
console.log(
  `tokens: ${String(usage.promptTokenCount ?? '?')} in, ${String(usage.candidatesTokenCount ?? '?')} out`,
);
console.log('verdict:', text.trim());
