/**
 * Guardrails.
 *
 * A camera pointed at a face and an opinion about it is a short walk from
 * medical advice, and this app is not a medical device. What keeps it on the
 * right side is not a disclaimer at the bottom of a screen but three things
 * enforced in code:
 *
 *   1. It never names a condition. The measurements are described in terms of
 *      what was measured — "redness concentrated over the cheeks and nose" —
 *      and never as a diagnosis. There is no dictionary of condition names in
 *      this codebase for it to reach for.
 *
 *   2. It refers out on specific, checkable triggers, with the reason. Not a
 *      blanket "see a doctor" on every screen, which people learn to ignore,
 *      but a particular sentence when a particular pattern shows up.
 *
 *   3. It states plainly what it does not do. The most important sentence in
 *      this file is the one about moles: this app does not screen for skin
 *      cancer, has no capability to, and says so where a person might otherwise
 *      assume a face scanner would notice.
 *
 * The reliability half of this file matters for a different reason. Makeup,
 * a beauty filter and a soft frame all make skin measure better than it is, and
 * a routine built on a flattered reading is worse than no routine. Those are
 * detected and the analysis is withheld rather than quietly degraded.
 */

import type { FeatureVector } from './featureSchema';
import { severityOf, type SignScore } from './signs';

export const NOT_A_DIAGNOSIS =
  'These are photographic measurements, not clinical findings. Axis describes what it measured and never names a condition.';

export const NOT_A_SCREENER =
  'Axis does not check moles or lesions for skin cancer. It has no ability to, and a clear scan says nothing about that. Anything new, changing, bleeding, or simply different from the rest — take it to a clinician, not to this app.';

export type ReferralUrgency = 'routine' | 'soon';

export interface Referral {
  readonly id: string;
  readonly urgency: ReferralUrgency;
  readonly headline: string;
  readonly body: string;
}

/**
 * Referral triggers.
 *
 * Each one names what was measured, why it is worth a professional's opinion,
 * and what that opinion buys. "See a dermatologist" without a reason is advice
 * nobody acts on.
 */
export function referralsFor(signs: readonly SignScore[], vector: FeatureVector): Referral[] {
  const referrals: Referral[] = [];

  const breakouts = severityOf(signs, 'breakouts');
  const redness = severityOf(signs, 'redness');
  const sensitivity = severityOf(signs, 'sensitivity');
  const uneven = severityOf(signs, 'unevenTone');

  if (breakouts >= 62) {
    referrals.push({
      id: 'inflammatory-load',
      urgency: 'soon',
      headline: 'Worth a clinician rather than a shelf',
      body: 'The inflammatory load measured here is above what over-the-counter products reliably shift. Prescription options work faster, and the reason to be quick is scarring: marks left by inflammation that lasted months are far harder to treat than the inflammation was.',
    });
  }

  if (redness >= 55 && vector.erythemaCentralBias >= 0.6 && vector.vesselDensity >= 0.4) {
    referrals.push({
      id: 'central-vascular',
      urgency: 'routine',
      headline: 'A pattern worth having looked at',
      body: 'Redness is concentrated over the central face with visible fine vessels. Axis will not say what that is — several different things look like this, and telling them apart needs an examination. It is worth asking, because the ones that respond to treatment respond much better early.',
    });
  }

  if (sensitivity >= 60 && severityOf(signs, 'dryness') >= 55) {
    referrals.push({
      id: 'barrier-failure',
      urgency: 'routine',
      headline: 'This is past what a routine change fixes',
      body: 'Reactivity and dryness are both high. If a gentle routine has not moved it in six weeks, that is the point to ask someone — persistent barrier failure often has a cause that no cleanser addresses.',
    });
  }

  if (uneven >= 60 && vector.spotSizeMean >= 0.6) {
    referrals.push({
      id: 'pigment-pattern',
      urgency: 'routine',
      headline: 'Large patches rather than discrete marks',
      body: 'The pigment measured here is in larger patches than post-inflammatory marks usually make. Different causes need different treatment, and some of them get worse with the wrong one, so it is worth an opinion before spending on actives.',
    });
  }

  if (vector.underEyeAsymmetry >= 0.7) {
    referrals.push({
      id: 'periorbital-asymmetry',
      urgency: 'routine',
      headline: 'One eye is reading much darker than the other',
      body: 'Usually this is lighting or how the head was turned — check the next scan first. If it holds across several scans in the same position, mention it to a clinician rather than treating it as a cosmetic problem.',
    });
  }

  return referrals;
}

export type ReliabilityIssue =
  | 'makeup'
  | 'filter'
  | 'soft'
  | 'colourCast'
  | 'landmarks'
  | 'coverage';

export interface ReliabilityFinding {
  readonly issue: ReliabilityIssue;
  readonly message: string;
  /** True when the finding is bad enough to withhold the analysis. */
  readonly blocking: boolean;
}

/**
 * Is this frame telling the truth?
 *
 * Makeup and filters both raise evenness and flatten texture, and they do it in
 * slightly different ways: foundation leaves pores filled but keeps some
 * micro-texture and shifts colour towards a uniform mask, while a smoothing
 * filter removes high-frequency detail almost entirely and leaves evenness
 * implausibly high. Neither can be measured through, so both are refused.
 *
 * The thresholds are deliberately conservative in one direction: it is much
 * better to ask for another photograph than to build a routine on a filtered
 * one.
 */
export interface FrameCondition {
  /** The composite confidence the capture assessment reports, 0..1. */
  readonly quality: number;
  /**
   * Sharpness on its own, 0..1.
   *
   * Gated separately from the composite because the composite cannot fall far
   * enough to be useful here: exposure and alignment hold it above a half even
   * on a completely defocused frame, so a rule written against it would never
   * fire. Texture, lines and pores all depend on sharpness specifically, and
   * that is the thing to test.
   */
  readonly sharpness: number;
}

export function assessReliability(
  vector: FeatureVector,
  frame: FrameCondition,
  regionsUsed: number,
): ReliabilityFinding[] {
  const findings: ReliabilityFinding[] = [];

  // A filtered frame: almost no surface texture anywhere, and an evenness
  // no real skin produces. Real smooth skin still has pores and micro-relief.
  if (vector.roughnessGlobal < 0.1 && vector.evenness > 0.86 && vector.poreDensityCheek < 0.08) {
    findings.push({
      issue: 'filter',
      message:
        'This frame has almost no surface texture at all. That is a smoothing filter or beauty mode, not skin — turn it off and take it again, or every reading here will be flattering and wrong.',
      blocking: true,
    });
  }

  // Makeup: pores filled and texture suppressed, but colour unusually uniform
  // while shine is either matted flat or plasticky.
  if (
    vector.poreCoverageTZone < 0.12 &&
    vector.evenness > 0.74 &&
    vector.roughnessGlobal < 0.22 &&
    vector.lightnessSpread < 0.25
  ) {
    findings.push({
      issue: 'makeup',
      message:
        'The surface reads as covered — pores filled, tone unusually uniform. Axis cannot measure skin through foundation. Scan on bare skin, before anything goes on.',
      blocking: true,
    });
  }

  if (frame.sharpness < 0.3 || frame.quality < 0.4) {
    findings.push({
      issue: 'soft',
      message:
        'The frame is soft. Texture, lines and pores all measure lower than they are on a blurred photograph, so the reading would be flattering rather than accurate.',
      blocking: true,
    });
  }

  if (vector.colourCast > 0.55) {
    findings.push({
      issue: 'colourCast',
      message:
        'Strong colour cast on the light. Redness and pigment are the readings this ruins — take it near a window rather than under a warm bulb.',
      blocking: false,
    });
  }

  if (vector.landmarkConfidence < 0.35) {
    findings.push({
      issue: 'landmarks',
      message:
        'The eyes and mouth could not be located cleanly, so anything positioned relative to them — under-eye readings, crow’s feet — is approximate. Face the camera straight on.',
      blocking: false,
    });
  }

  if (regionsUsed < 9) {
    findings.push({
      issue: 'coverage',
      message:
        'Several regions of the face were out of frame or turned away. The readings that survived are shown; the rest are marked unmeasured rather than guessed.',
      blocking: false,
    });
  }

  return findings;
}

export function isBlocked(findings: readonly ReliabilityFinding[]): boolean {
  return findings.some((finding) => finding.blocking);
}

/**
 * Standing notes shown with every analysis.
 *
 * Kept short on purpose. A wall of caveats gets scrolled past, and then the one
 * that mattered — the mole sentence — goes with it.
 */
export const STANDING_NOTES: readonly string[] = [
  NOT_A_DIAGNOSIS,
  NOT_A_SCREENER,
  'Severity is scored 0–100 against this app’s own scale. It is comparable between your own scans and meaningless between two people.',
  'Nothing here is a substitute for a clinician who can see your skin in person, take a history, and touch it.',
];

/** Ingredient advice always carries this, whatever the routine says. */
export const ROUTINE_NOTE =
  'Ingredients and categories, never brands: concentration, pH and formulation matter more than the name on the bottle, and Axis has seen none of them. Patch test anything new on the jaw for three nights.';
