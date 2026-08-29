/**
 * Is this pair of photographs even comparable?
 *
 * The failure this exists to stop, measured rather than imagined: two real
 * photographs of one person's neck, taken in a single session, produced
 * "improved, noticeable, confidence 0.85" one way round and "worse,
 * noticeable, 0.85" the other. Nothing about the skin had changed. The judge
 * listed the difference in its own confounds both times and gave a confident
 * directional verdict anyway, and hardening the prompt to forbid exactly that
 * changed nothing. The model will not police this, so the product must.
 *
 * WHAT ACTUALLY DIFFERS, and it is not what it first looks like.
 *
 * Exposure was the obvious suspect and it is the wrong one. Measured against a
 * documented four-week acne treatment response as a positive control:
 *
 *                                   brightness delta   skin-fraction ratio
 *   true improvement, left cheek           5.91               1.02
 *   true improvement, right cheek         14.19               1.12
 *   false verdict, same skin              14.79               5.06
 *
 * Brightness cannot separate these: a cutoff tight enough to reject the false
 * pair also rejects a genuine clinical improvement, by 0.6. That is because
 * clearing acne changes global brightness too, so signal and nuisance are
 * entangled in the same statistic. Normalising illumination against clear skin
 * does not rescue it either — tried, and the false pair survived unchanged.
 *
 * Framing separates them cleanly. The false pair has five times more skin in
 * frame, because the second photo was taken from much further away: the
 * lesions genuinely occupy less of the image, so "less acne visible" is true
 * of the photograph and false of the person. Lesion density relative to skin
 * moved by a comparable amount in all three pairs (0.75 / 0.84 / 0.72), which
 * confirms the lesions were never what differed.
 *
 * So the question this asks is "were these framed the same way", and the
 * margin is 1.12 against 5.06 rather than 0.6 of a luma step.
 *
 * We do not normalise the photographs. We block a pair that cannot support a
 * conclusion, warn on one that is merely different, and never silently
 * "correct" an image into agreeing with us.
 */

import { luma, type Raster } from '../analysis/pixels';

export interface Comparability {
  /** False only when the pair is unusable. A warning still leaves this true. */
  readonly ok: boolean;
  /** Set when something moved enough to be worth telling the user about. */
  readonly warning: string | null;
  /** Plain-language reason, for the user, when `ok` is false. */
  readonly reason: string | null;
  /**
   * How much more of one frame is skin than the other, always >= 1.
   * The primary signal: how far the camera moved between the two shots.
   */
  readonly framingRatio: number;
  /** Mean luma difference, 0–255. Secondary, and weak — see above. */
  readonly brightnessDelta: number;
}

/**
 * Thresholds.
 *
 * Framing is where the evidence is, so it carries the decision. True pairs
 * measured 1.02 and 1.12; the false pair 5.06. A block at 2.0 sits far from
 * both, which is the opposite of the brightness cutoff it replaces.
 *
 * Brightness only warns. It cannot be trusted to block, having been shown to
 * reject a real improvement, but a large shift is still worth mentioning.
 *
 * Three pairs cannot calibrate anything properly. Both figures are returned on
 * every comparison so the right values become readable off real check-ins.
 */
export const MAX_FRAMING_RATIO = 2.0;
export const WARN_FRAMING_RATIO = 1.4;
export const WARN_BRIGHTNESS_DELTA = 18;

/** Below this there is no face in frame and a ratio would be meaningless. */
const MIN_SKIN_FRACTION = 0.02;

/**
 * A deliberately TIGHTER skin gate than `analysis/face.ts` uses, and the
 * difference is the whole point.
 *
 * That one is tuned not to miss a face, so it errs towards including pixels.
 * For deciding "is there a face here" a false positive is harmless. For a
 * framing ratio it is fatal: measured on the real failing pair, the permissive
 * bounds swallow a pale background as skin and the ratio collapses from 5.06
 * to 1.06 — the gate then waves through the exact pair it exists to catch.
 *
 * So this narrows the chroma window and lifts the luma floor to exclude
 * washed-out background, at the cost of clipping some genuine skin. Losing a
 * little skin from both frames barely moves a ratio; gaining a wall does.
 */
export function skinFraction(raster: Raster): number {
  const { data } = raster;
  const total = Math.floor(data.length / 4);
  if (total === 0) return 0;
  let count = 0;
  for (let p = 0; p < data.length; p += 4) {
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    const y = 0.299 * r + 0.587 * g + 0.114 * b;
    const cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b;
    const cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b;
    if (y > 50 && cb > 77 && cb < 127 && cr > 133 && cr < 173) count += 1;
  }
  return count / total;
}

function meanLuma(raster: Raster): number {
  const values = luma(raster);
  if (values.length === 0) return 0;
  let sum = 0;
  for (const value of values) sum += value;
  return sum / values.length;
}

export function compareCaptures(baseline: Raster, current: Raster): Comparability {
  const skinA = skinFraction(baseline);
  const skinB = skinFraction(current);
  const brightnessDelta = Math.abs(meanLuma(baseline) - meanLuma(current));

  // Too little skin in either frame and the ratio says nothing; fall back to
  // letting it through rather than blocking on a number we do not trust.
  const measurable = skinA >= MIN_SKIN_FRACTION && skinB >= MIN_SKIN_FRACTION;
  const framingRatio = measurable ? Math.max(skinA, skinB) / Math.min(skinA, skinB) : 1;

  if (framingRatio > MAX_FRAMING_RATIO) {
    return {
      ok: false,
      warning: null,
      reason:
        'This photo was taken from a very different distance to your baseline, so a comparison would not mean much. Try to match the faded outline.',
      framingRatio,
      brightnessDelta,
    };
  }

  if (framingRatio > WARN_FRAMING_RATIO) {
    return {
      ok: true,
      // Warned, not blocked: a real change can happen in a slightly
      // differently framed photo, and throwing that away is the worse error.
      warning: 'You were a bit closer or further away than your baseline photo.',
      reason: null,
      framingRatio,
      brightnessDelta,
    };
  }

  if (brightnessDelta > WARN_BRIGHTNESS_DELTA) {
    return {
      ok: true,
      warning:
        'The light was different from your baseline, which can look like a change on its own.',
      reason: null,
      framingRatio,
      brightnessDelta,
    };
  }

  return { ok: true, warning: null, reason: null, framingRatio, brightnessDelta };
}

/** What to tell the user, live, before they take the shot. */
export type FramingHint = 'closer' | 'back' | 'good';

/**
 * Live framing guidance.
 *
 * The same ratio the gate blocks on, turned around: rather than rejecting a
 * photo after it has been taken, tell the user which way to move while the
 * viewfinder is still open. Preventing the mismatched capture is worth far
 * more than detecting it, because a rejected check-in is a check-in the user
 * did not get to make.
 *
 * Returns null when there is too little skin in either frame for the ratio to
 * mean anything — silence is better than confidently pointing the wrong way.
 */
export function framingHint(baselineSkin: number, currentSkin: number): FramingHint | null {
  if (baselineSkin < MIN_SKIN_FRACTION || currentSkin < MIN_SKIN_FRACTION) return null;
  const ratio = currentSkin / baselineSkin;
  // Guide from the warn threshold, not the block threshold: by the time a
  // capture would be blocked the user has already drifted a long way.
  if (ratio > WARN_FRAMING_RATIO) return 'back';
  if (ratio < 1 / WARN_FRAMING_RATIO) return 'closer';
  return 'good';
}

export function framingHintText(hint: FramingHint): string {
  if (hint === 'closer') return 'Move a little closer';
  if (hint === 'back') return 'Move back a little';
  return 'Framing matches — hold it';
}
