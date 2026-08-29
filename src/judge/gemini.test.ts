import { describe, expect, it, vi } from 'vitest';
import { createGeminiJudge } from './gemini';
import { JudgeError, JudgeRefusedError } from './types';

const IMAGE = 'data:image/jpeg;base64,AAAA';

function reply(payload: unknown, init?: ResponseInit): typeof fetch {
  return vi.fn().mockResolvedValue(new Response(JSON.stringify(payload), init)) as typeof fetch;
}

function verdictPayload(body: unknown) {
  return { candidates: [{ content: { parts: [{ text: JSON.stringify(body) }] } }] };
}

const request = { baseline: IMAGE, current: IMAGE, target: 'my acne' };

/** Retries are real in production; tests must not actually wait for them. */
const noSleep = () => Promise.resolve();

describe('gemini judge', () => {
  it('parses a verdict and clamps a confidence outside 0-1', async () => {
    const judge = createGeminiJudge({
      apiKey: 'k',
      sleepImpl: noSleep,
      fetchImpl: reply(
        verdictPayload({
          direction: 'improved',
          magnitude: 'slight',
          confidence: 1.4,
          evidence: ['fewer spots on left cheek'],
          confounds: ['warmer light'],
        }),
      ),
    });

    const verdict = await judge.compare(request);
    expect(verdict.direction).toBe('improved');
    expect(verdict.magnitude).toBe('slight');
    expect(verdict.confidence).toBe(1);
    expect(verdict.evidence).toEqual(['fewer spots on left cheek']);
    expect(verdict.confounds).toEqual(['warmer light']);
  });

  it('drops magnitude when nothing changed, whatever the model said', async () => {
    const judge = createGeminiJudge({
      apiKey: 'k',
      sleepImpl: noSleep,
      fetchImpl: reply(
        verdictPayload({
          direction: 'unchanged',
          magnitude: 'major',
          confidence: 0.6,
          evidence: [],
          confounds: [],
        }),
      ),
    });
    // "unchanged, major" is incoherent; reporting it would imply a change the
    // model did not claim.
    await expect(judge.compare(request)).resolves.toMatchObject({ magnitude: null });
  });

  it('reports a safety block as a refusal, not a generic failure', async () => {
    const judge = createGeminiJudge({
      apiKey: 'k',
      sleepImpl: noSleep,
      fetchImpl: reply({ promptFeedback: { blockReason: 'SAFETY' } }),
    });
    await expect(judge.compare(request)).rejects.toBeInstanceOf(JudgeRefusedError);
  });

  it('treats a SAFETY finish reason as a refusal too', async () => {
    const judge = createGeminiJudge({
      apiKey: 'k',
      sleepImpl: noSleep,
      fetchImpl: reply({ candidates: [{ finishReason: 'SAFETY' }] }),
    });
    await expect(judge.compare(request)).rejects.toBeInstanceOf(JudgeRefusedError);
  });

  it('rejects an unknown direction rather than inventing one', async () => {
    const judge = createGeminiJudge({
      apiKey: 'k',
      sleepImpl: noSleep,
      fetchImpl: reply(verdictPayload({ direction: 'better!', confidence: 0.9 })),
    });
    await expect(judge.compare(request)).rejects.toBeInstanceOf(JudgeError);
  });

  it('sends both images and the target in one request', async () => {
    const fetchImpl = reply(
      verdictPayload({
        direction: 'unchanged',
        magnitude: 'none',
        confidence: 0.5,
        evidence: [],
        confounds: [],
      }),
    );
    const judge = createGeminiJudge({ apiKey: 'secret', fetchImpl, sleepImpl: noSleep });
    await judge.compare({ ...request, daysApart: 14 });

    const [url, init] = (fetchImpl as unknown as ReturnType<typeof vi.fn>).mock.calls[0] as [
      string,
      RequestInit,
    ];
    expect(url).toContain('generativelanguage.googleapis.com');
    expect((init.headers as Record<string, string>)['x-goog-api-key']).toBe('secret');

    const body = JSON.parse(init.body as string) as {
      contents: { parts: { text?: string; inlineData?: unknown }[] }[];
    };
    const parts = body.contents[0]?.parts ?? [];
    expect(parts.filter((part) => part.inlineData !== undefined)).toHaveLength(2);
    expect(parts[0]?.text).toContain('my acne');
    expect(parts[0]?.text).toContain('14 days apart');
  });
});

describe('retrying a busy provider', () => {
  it('retries a 503 and succeeds on a later attempt', async () => {
    // Live testing saw roughly half of calls return 503 "high demand"; without
    // this, someone who just took a photo would be told the app failed.
    const ok = verdictPayload({
      direction: 'improved',
      magnitude: 'slight',
      confidence: 0.7,
      evidence: [],
      confounds: [],
    });
    const fetchImpl = vi
      .fn()
      .mockResolvedValueOnce(new Response('busy', { status: 503 }))
      .mockResolvedValueOnce(new Response(JSON.stringify(ok))) as unknown as typeof fetch;

    const judge = createGeminiJudge({ apiKey: 'k', fetchImpl, sleepImpl: noSleep });
    await expect(judge.compare(request)).resolves.toMatchObject({ direction: 'improved' });
    expect(fetchImpl).toHaveBeenCalledTimes(2);
  });

  it('gives up after maxAttempts with a message that is not alarming', async () => {
    const fetchImpl = vi
      .fn()
      .mockResolvedValue(new Response('busy', { status: 503 })) as unknown as typeof fetch;
    const judge = createGeminiJudge({ apiKey: 'k', fetchImpl, sleepImpl: noSleep, maxAttempts: 3 });

    await expect(judge.compare(request)).rejects.toThrow(/busy right now/i);
    expect(fetchImpl).toHaveBeenCalledTimes(3);
  });

  it('does NOT retry a safety refusal', async () => {
    // Refusals are deterministic. Retrying wastes the user's time and money
    // and will never produce a different answer.
    const fetchImpl = vi
      .fn()
      .mockResolvedValue(
        new Response('blocked for safety', { status: 400 }),
      ) as unknown as typeof fetch;
    const judge = createGeminiJudge({ apiKey: 'k', fetchImpl, sleepImpl: noSleep });

    await expect(judge.compare(request)).rejects.toBeInstanceOf(JudgeRefusedError);
    expect(fetchImpl).toHaveBeenCalledTimes(1);
  });

  it('retries a dropped connection', async () => {
    const ok = verdictPayload({
      direction: 'unchanged',
      magnitude: 'none',
      confidence: 0.5,
      evidence: [],
      confounds: [],
    });
    const fetchImpl = vi
      .fn()
      .mockRejectedValueOnce(new TypeError('network error'))
      .mockResolvedValueOnce(new Response(JSON.stringify(ok))) as unknown as typeof fetch;

    const judge = createGeminiJudge({ apiKey: 'k', fetchImpl, sleepImpl: noSleep });
    await expect(judge.compare(request)).resolves.toMatchObject({ direction: 'unchanged' });
    expect(fetchImpl).toHaveBeenCalledTimes(2);
  });
});
