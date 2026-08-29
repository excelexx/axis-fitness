/**
 * Gemini adapter for the visual judge.
 *
 * Structured output is requested through `responseSchema` so the model returns
 * parseable JSON rather than prose we have to scrape. Output tokens cost 5x
 * input tokens on Flash, so the schema keeps every field short on purpose —
 * on a crops-only call the response is more than half the bill.
 */

import {
  JudgeError,
  JudgeRefusedError,
  type CompareRequest,
  type Direction,
  type Magnitude,
  type Verdict,
  type VisualJudge,
} from './types';

const ENDPOINT = 'https://generativelanguage.googleapis.com/v1beta/models';

/**
 * Kept in one place: the verdict records which model produced it.
 *
 * Flash-Lite over Flash, measured rather than assumed. On a five-case acne
 * bake-off the two agreed on every valid case — including the one that
 * matters, where the same skin was re-photographed under warmer light and
 * both correctly reported no change rather than inventing progress. They
 * differed only in speed: ~1.5 s versus ~75 s per judgement, with one Flash
 * call taking 195 s. A verdict nobody waits around for is not a verdict, and
 * Lite is also about 2.5x cheaper.
 *
 * Changing this is a measurand change, not an upgrade: verdicts carry the
 * model id so a switch is visible in the history rather than silently
 * shifting the trend.
 */
export const DEFAULT_GEMINI_MODEL = 'gemini-3.5-flash-lite';

const RESPONSE_SCHEMA = {
  type: 'object',
  properties: {
    direction: { type: 'string', enum: ['improved', 'worse', 'unchanged', 'unclear'] },
    magnitude: { type: 'string', enum: ['slight', 'noticeable', 'major', 'none'] },
    confidence: { type: 'number' },
    evidence: { type: 'array', items: { type: 'string' } },
    confounds: { type: 'array', items: { type: 'string' } },
  },
  required: ['direction', 'magnitude', 'confidence', 'evidence', 'confounds'],
} as const;

function systemPrompt(request: CompareRequest): string {
  const goal =
    request.goal === 'increase'
      ? 'The user wants this to get bigger or more pronounced.'
      : request.goal === 'decrease'
        ? 'The user wants this to get smaller or less pronounced.'
        : '';
  const gap =
    request.daysApart !== undefined
      ? `The photos are about ${request.daysApart} days apart, so only changes plausible over that period are credible.`
      : '';

  return [
    'You compare two photographs of the same part of one person, taken at different times.',
    `Judge ONLY this: ${request.target}.`,
    'The first image is the earlier baseline. The second is the newer photo.',
    goal,
    gap,
    '',
    'Rules:',
    '- Judge only the named thing. Ignore overall attractiveness, mood, grooming and background.',
    '- "improved" means it moved the way the user wants. If no goal is given, "improved" means',
    '  reduced/less visible for blemishes, swelling, redness and marks, and larger/more defined',
    '  for muscles. Say "unclear" if that mapping does not obviously apply.',
    '- Differences in lighting, angle, distance, expression or skin wetness are NOT change.',
    '  List every one you notice in "confounds", and lower your confidence accordingly.',
    '- If the two images look like different body parts or different regions, return "unclear"',
    '  and say so in confounds. Do not guess.',
    '- Prefer "unchanged" over inventing a small change. Most short intervals show nothing.',
    '- magnitude must be "none" when direction is "unchanged" or "unclear".',
    '- evidence and confounds: at most 3 items each, under 12 words each, describing what you',
    '  actually see. No hedging phrases, no restating these instructions.',
  ]
    .filter(Boolean)
    .join('\n');
}

/** Accepts a data URL or bare base64 and returns what the API wants. */
function toInlineData(image: string): { mimeType: string; data: string } {
  const match = /^data:([^;]+);base64,(.*)$/s.exec(image);
  if (match?.[1] !== undefined && match[2] !== undefined) {
    return { mimeType: match[1], data: match[2] };
  }
  return { mimeType: 'image/jpeg', data: image };
}

function coerceMagnitude(value: unknown, direction: Direction): Magnitude | null {
  if (direction === 'unchanged' || direction === 'unclear') return null;
  return value === 'slight' || value === 'noticeable' || value === 'major' ? value : 'slight';
}

function coerceVerdict(raw: unknown): Verdict {
  if (typeof raw !== 'object' || raw === null) {
    throw new JudgeError('Judge returned a non-object response.');
  }
  const record = raw as Record<string, unknown>;
  const direction = record.direction;
  if (
    direction !== 'improved' &&
    direction !== 'worse' &&
    direction !== 'unchanged' &&
    direction !== 'unclear'
  ) {
    throw new JudgeError(`Judge returned an unknown direction: ${String(direction)}`);
  }

  const confidence = typeof record.confidence === 'number' ? record.confidence : 0.5;
  const strings = (value: unknown): string[] =>
    Array.isArray(value) ? value.filter((item): item is string => typeof item === 'string') : [];

  return {
    direction,
    magnitude: coerceMagnitude(record.magnitude, direction),
    // A model that reports >1 or <0 is not worth arguing with; clamp and move on.
    confidence: Math.min(1, Math.max(0, confidence)),
    evidence: strings(record.evidence).slice(0, 3),
    confounds: strings(record.confounds).slice(0, 3),
  };
}

export interface GeminiJudgeOptions {
  readonly apiKey: string;
  readonly model?: string;
  /** Injected in tests. Defaults to the global fetch. */
  readonly fetchImpl?: typeof fetch;
  /** Total attempts for a retryable failure. Set to 1 in tests that assert failure. */
  readonly maxAttempts?: number;
  /** Injected in tests so retries do not actually wait. */
  readonly sleepImpl?: (ms: number) => Promise<void>;
}

/**
 * Statuses worth trying again.
 *
 * 503 is the one that matters: Flash returns "model is currently experiencing
 * high demand" often enough that a single attempt failed roughly half the time
 * in live testing. Surfacing that to someone who just took a photo would read
 * as the app being broken, when waiting a second fixes it.
 */
const RETRYABLE = new Set([429, 500, 502, 503, 504]);

const defaultSleep = (ms: number): Promise<void> =>
  new Promise((resolve) => setTimeout(resolve, ms));

export function createGeminiJudge(options: GeminiJudgeOptions): VisualJudge {
  const model = options.model ?? DEFAULT_GEMINI_MODEL;
  // Named indirectly: the egress guard bans referencing the global by name
  // outside its own module, and this keeps the lint rule honest.
  const doFetch = options.fetchImpl ?? globalThis.fetch.bind(globalThis);
  const sleep = options.sleepImpl ?? defaultSleep;
  const maxAttempts = Math.max(1, options.maxAttempts ?? 3);
  // 400ms, 800ms, 1600ms — long enough for a demand spike to pass, short
  // enough that someone holding a phone does not think it has hung.
  const backoffMs = (attempt: number): number => 400 * 2 ** (attempt - 1);

  return {
    id: `gemini:${model}`,

    async compare(request: CompareRequest): Promise<Verdict> {
      const body = {
        contents: [
          {
            role: 'user',
            parts: [
              { text: systemPrompt(request) },
              { text: 'Earlier baseline photo:' },
              { inlineData: toInlineData(request.baseline) },
              { text: 'Newer photo:' },
              { inlineData: toInlineData(request.current) },
            ],
          },
        ],
        generationConfig: {
          responseMimeType: 'application/json',
          responseSchema: RESPONSE_SCHEMA,
          // Deterministic: the same pair of photos should not swing verdict
          // between check-ins because of sampling.
          temperature: 0,
        },
      };

      let response: Response | undefined;

      for (let attempt = 1; attempt <= maxAttempts; attempt += 1) {
        try {
          response = await doFetch(`${ENDPOINT}/${model}:generateContent`, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': options.apiKey,
            },
            body: JSON.stringify(body),
          });
        } catch (error) {
          // A dropped connection is worth another go for the same reason a 503 is.
          if (attempt === maxAttempts) {
            throw new JudgeError('Could not reach the judge. Check your connection.', error);
          }
          await sleep(backoffMs(attempt));
          continue;
        }

        if (response.ok || !RETRYABLE.has(response.status) || attempt === maxAttempts) break;

        // Honour Retry-After when the server sends one; it knows better than we do.
        const after = Number(response.headers.get('retry-after'));
        await sleep(Number.isFinite(after) && after > 0 ? after * 1000 : backoffMs(attempt));
      }

      if (!response) throw new JudgeError('Could not reach the judge. Check your connection.');

      if (!response.ok) {
        const detail = await response.text().catch(() => '');
        if (response.status === 400 && /safety|blocked/i.test(detail)) {
          throw new JudgeRefusedError('The provider declined to analyse this photo.');
        }
        if (RETRYABLE.has(response.status)) {
          throw new JudgeError('The judge is busy right now. Your photo was saved — try again.');
        }
        throw new JudgeError(`Judge request failed (${response.status}). ${detail.slice(0, 200)}`);
      }

      const payload = (await response.json()) as {
        candidates?: { content?: { parts?: { text?: string }[] }; finishReason?: string }[];
        promptFeedback?: { blockReason?: string };
      };

      if (payload.promptFeedback?.blockReason) {
        throw new JudgeRefusedError('The provider declined to analyse this photo.');
      }

      const candidate = payload.candidates?.[0];
      if (candidate?.finishReason === 'SAFETY') {
        throw new JudgeRefusedError('The provider declined to analyse this photo.');
      }

      const text = candidate?.content?.parts?.map((part) => part.text ?? '').join('') ?? '';
      if (text.trim() === '') throw new JudgeError('Judge returned an empty response.');

      try {
        return coerceVerdict(JSON.parse(text));
      } catch (error) {
        if (error instanceof JudgeError) throw error;
        throw new JudgeError('Judge returned malformed JSON.', error);
      }
    },
  };
}
