import { describe, expect, it } from 'vitest';
import {
  compareCaptures,
  framingHint,
  framingHintText,
  MAX_FRAMING_RATIO,
  WARN_FRAMING_RATIO,
} from './comparability';
import type { Raster } from '../analysis/pixels';

const SIZE = 64;

/**
 * A frame containing a patch of skin-toned pixels over a dark background.
 *
 * `skinFrac` is the share of the frame that is skin, which is the thing the
 * gate actually measures — it stands in for how close the camera was.
 */
function frame(skinFrac: number, level = 190): Raster {
  const data = new Uint8ClampedArray(SIZE * SIZE * 4);
  const skinPixels = Math.round(SIZE * SIZE * skinFrac);
  for (let i = 0; i < SIZE * SIZE; i += 1) {
    const isSkin = i < skinPixels;
    // Values inside the YCbCr gate the analysis layer uses for skin.
    data[i * 4] = isSkin ? level : 12;
    data[i * 4 + 1] = isSkin ? Math.round(level * 0.72) : 12;
    data[i * 4 + 2] = isSkin ? Math.round(level * 0.62) : 12;
    data[i * 4 + 3] = 255;
  }
  return { width: SIZE, height: SIZE, data };
}

describe('capture comparability', () => {
  it('passes a pair framed the same way, silently', () => {
    const r = compareCaptures(frame(0.6), frame(0.6));
    expect(r.ok).toBe(true);
    expect(r.warning).toBeNull();
    expect(r.framingRatio).toBeCloseTo(1, 1);
  });

  it('still judges a real improvement, which barely changes framing', () => {
    // THE case that reshaped this file twice. A documented four-week treatment
    // response framed at a ratio of 1.02 and 1.12. An earlier brightness
    // cutoff threw one of those away; this must not.
    const r = compareCaptures(frame(0.624), frame(0.699));
    expect(r.ok).toBe(true);
    expect(r.warning).toBeNull();
    expect(r.framingRatio).toBeLessThan(WARN_FRAMING_RATIO);
  });

  it('blocks the framing gap that produced a confident false verdict', () => {
    // The real failing pair: 0.078 skin to 0.393, a ratio of 5.06. The photo
    // was taken from much further away, so the lesions occupied less of the
    // frame and the judge read that as healing.
    const r = compareCaptures(frame(0.078), frame(0.393));
    expect(r.ok).toBe(false);
    expect(r.framingRatio).toBeGreaterThan(MAX_FRAMING_RATIO);
    expect(r.reason).toMatch(/distance/i);
  });

  it('treats the two directions of a framing change identically', () => {
    const near = compareCaptures(frame(0.1), frame(0.5));
    const far = compareCaptures(frame(0.5), frame(0.1));
    expect(near.ok).toBe(false);
    expect(far.ok).toBe(false);
    expect(near.framingRatio).toBeCloseTo(far.framingRatio, 5);
  });

  it('warns rather than blocks in the ambiguous band', () => {
    const r = compareCaptures(frame(0.4), frame(0.4 * 1.6));
    expect(r.ok).toBe(true);
    expect(r.warning).toMatch(/closer or further/i);
  });

  it('warns on a large light change without blocking on it', () => {
    // Brightness may never block: it was shown to reject a genuine clinical
    // improvement, so it only ever earns a mention.
    const r = compareCaptures(frame(0.6, 230), frame(0.6, 120));
    expect(r.ok).toBe(true);
    expect(r.warning).toMatch(/light/i);
  });

  it('does not block when there is too little skin to measure', () => {
    // An empty or mostly-background frame gives a meaningless ratio. Better to
    // let the judge see it than to refuse on a number we do not believe.
    const r = compareCaptures(frame(0.001), frame(0.5));
    expect(r.ok).toBe(true);
    expect(r.framingRatio).toBe(1);
  });

  it('keeps the framing block clear of where real change lives', () => {
    // Guards the regression: true pairs measured 1.02 and 1.12.
    expect(WARN_FRAMING_RATIO).toBeGreaterThan(1.2);
    expect(MAX_FRAMING_RATIO).toBeGreaterThan(WARN_FRAMING_RATIO);
  });
});

describe('live framing hint', () => {
  it('says nothing is wrong when framing matches', () => {
    expect(framingHint(0.5, 0.5)).toBe('good');
    expect(framingHint(0.5, 0.55)).toBe('good');
  });

  it('points the right way, which is the whole job', () => {
    // More skin in frame than the baseline means the camera is nearer, so the
    // user must move BACK. Getting this backwards would actively push them
    // further from a comparable shot on every check-in.
    expect(framingHint(0.2, 0.6)).toBe('back');
    expect(framingHint(0.6, 0.2)).toBe('closer');
  });

  it('stays quiet when there is too little skin to judge', () => {
    expect(framingHint(0.001, 0.5)).toBeNull();
    expect(framingHint(0.5, 0.001)).toBeNull();
  });

  it('guides well before the capture would be blocked', () => {
    // A ratio that would only warn on capture should already be nudging the
    // user, otherwise the guidance arrives too late to prevent anything.
    const justOverWarn = WARN_FRAMING_RATIO + 0.05;
    expect(framingHint(0.4, 0.4 * justOverWarn)).toBe('back');
    expect(justOverWarn).toBeLessThan(MAX_FRAMING_RATIO);
  });

  it('has copy for every hint', () => {
    for (const h of ['closer', 'back', 'good'] as const) {
      expect(framingHintText(h).length).toBeGreaterThan(0);
    }
    expect(framingHintText('closer')).toMatch(/closer/i);
    expect(framingHintText('back')).toMatch(/back/i);
  });
});
