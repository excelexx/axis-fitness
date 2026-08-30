/**
 * Signs: the individual readings a person actually recognises.
 *
 * The classifier answers four broad questions. This file answers the fourteen
 * specific ones — "are my pores worse", "is that a shadow or a bag", "is the
 * redness spreading" — and it does so with explicit weighted combinations of
 * named features rather than with a model.
 *
 * That split is deliberate. A sign is something the user can check against the
 * mirror, so it has to be explainable in one sentence and it has to move for a
 * reason. Every score below can be read off its weights, and every score
 * carries the features that drove it so the readout can say which.
 *
 * Three distinctions here are worth more than the arithmetic:
 *
 *   dryness vs dehydration   dryness is missing lipid — it flakes, and it is a
 *                            property of the skin. Dehydration is missing water
 *                            — it shows as fine crepe texture and it happens to
 *                            oily skin too. They take opposite products, and
 *                            conflating them is the single most common mistake
 *                            in consumer skin advice.
 *   circles vs bags          a bag is a convexity and a circle is a colour.
 *                            One is structural and the other is not, and no
 *                            eye cream moves the first.
 *   redness vs sensitivity   a flushed face is not necessarily a reactive one.
 *                            Sensitivity is scored from patchiness, vessels and
 *                            barrier texture, not from how red the skin is.
 *
 * Severity is 0..100 and comparable across days, not across people.
 */

import { FACE_SIGN_IDS, type FaceSignId } from '../domain/types';
import { FEATURE_META, type FeatureId, type FeatureVector } from './featureSchema';
import { REGION_LABEL, type RegionId } from './regions';

/**
 * The sign vocabulary lives in the domain because it is persisted with every
 * scan and the vault's validator has to know it. This module owns how the
 * scores are computed, not what they are called.
 */
export const SIGN_IDS = FACE_SIGN_IDS;

export type SignId = FaceSignId;

export type SignBand = 'clear' | 'mild' | 'moderate' | 'marked';

export interface SignScore {
  readonly id: SignId;
  readonly label: string;
  /** 0..100. Comparable across days for one person, not between people. */
  readonly severity: number;
  readonly band: SignBand;
  /** 0..1 — how much the frame supported this particular reading. */
  readonly confidence: number;
  /** One sentence saying what was measured, for the readout row. */
  readonly detail: string;
  readonly regions: readonly RegionId[];
  /** Features that contributed most, largest first. */
  readonly drivers: readonly FeatureId[];
}

interface SignDefinition {
  readonly id: SignId;
  readonly label: string;
  /** Feature weights. Positive raises severity, negative lowers it. */
  readonly weights: Partial<Record<FeatureId, number>>;
  /** Added before scaling — sets where "nothing to report" sits. */
  readonly offset: number;
  readonly regions: readonly RegionId[];
  readonly detail: (vector: FeatureVector, severity: number) => string;
}

const BAND_THRESHOLDS: readonly { band: SignBand; below: number }[] = [
  { band: 'clear', below: 18 },
  { band: 'mild', below: 38 },
  { band: 'moderate', below: 62 },
  { band: 'marked', below: Infinity },
];

export function bandFor(severity: number): SignBand {
  for (const entry of BAND_THRESHOLDS) {
    if (severity < entry.below) return entry.band;
  }
  return 'marked';
}

export const BAND_LABEL: Record<SignBand, string> = {
  clear: 'clear',
  mild: 'mild',
  moderate: 'moderate',
  marked: 'marked',
};

const DEFINITIONS: readonly SignDefinition[] = [
  {
    id: 'oiliness',
    label: 'Oiliness',
    // Weighted towards the T-zone because that is where sebum actually is, and
    // towards diffuseness because a tight highlight is a lamp, not oil.
    weights: {
      shineTZone: 0.34,
      shineNose: 0.16,
      shineForehead: 0.14,
      shineIntensity: 0.12,
      shineDiffuseness: 0.1,
      poreCoverageTZone: 0.08,
      shineChin: 0.06,
      // A frame under a hard cast over-reads shine, so it is discounted.
      colourCast: -0.1,
    },
    offset: -0.05,
    regions: ['forehead', 'nose', 'glabella'],
    detail: (vector) =>
      `Specular highlight over ${percentOf(vector.shineTZone * 0.35)} of the T-zone.`,
  },
  {
    id: 'dryness',
    label: 'Dryness',
    weights: {
      flakeUZone: 0.34,
      flakeCheek: 0.24,
      flakeTZone: 0.12,
      roughnessCheek: 0.16,
      roughnessGlobal: 0.1,
      // Oil and flaking rarely coexist; measured shine argues against dryness.
      shineUZone: -0.14,
    },
    offset: 0.0,
    regions: ['cheekLeft', 'cheekRight', 'jawLeft', 'jawRight'],
    detail: (vector) =>
      `${percentOf(vector.flakeUZone * 0.06)} of the outer face reads as light-scattering scale.`,
  },
  {
    id: 'dehydration',
    label: 'Dehydration',
    // Fine crepe texture without flaking, and without it being lines. This is
    // the one that goes with oily skin, which is why shine is not subtracted.
    weights: {
      microtextureU: 0.4,
      roughnessGlobal: 0.22,
      lineUnderEye: 0.16,
      underEyeLineDensity: 0.12,
      flakeUZone: -0.08,
      lineForeheadLongest: -0.1,
    },
    offset: 0.02,
    regions: ['cheekLeft', 'cheekRight', 'periorbitalLeft', 'periorbitalRight'],
    detail: () => 'Fine surface texture without flaking — a water deficit rather than a lipid one.',
  },
  {
    id: 'redness',
    label: 'Redness',
    weights: {
      erythemaGlobal: 0.34,
      erythemaCheek: 0.24,
      erythemaNose: 0.14,
      erythemaCentralBias: 0.14,
      vesselDensity: 0.14,
    },
    offset: -0.08,
    regions: ['cheekLeft', 'cheekRight', 'nose'],
    detail: (vector) =>
      vector.erythemaCentralBias > 0.55
        ? 'Redness concentrated over the cheeks and nose rather than spread evenly.'
        : 'Redness measured on the haemoglobin channel, corrected for skin tone.',
  },
  {
    id: 'sensitivity',
    label: 'Reactivity',
    // Deliberately not driven by how red the skin is: a permanently flushed
    // complexion is not the same as one that reacts.
    weights: {
      erythemaPatchiness: 0.3,
      vesselDensity: 0.22,
      erythemaSpread: 0.18,
      roughnessCheek: 0.14,
      flakeCheek: 0.12,
      erythemaCentralBias: 0.1,
      evenness: -0.08,
    },
    offset: -0.02,
    regions: ['cheekLeft', 'cheekRight', 'nose'],
    detail: () => 'Patchy redness, visible fine vessels and barrier texture, taken together.',
  },
  {
    id: 'breakouts',
    label: 'Breakouts',
    weights: {
      lesionDensityTZone: 0.36,
      lesionDensityUZone: 0.26,
      lesionSizeMean: 0.18,
      erythemaPatchiness: 0.12,
      shineTZone: 0.08,
    },
    offset: 0.0,
    regions: ['forehead', 'cheekLeft', 'cheekRight', 'chin', 'jawLeft', 'jawRight'],
    detail: () => 'Discrete inflamed spots, size-gated so pores and marks are excluded.',
  },
  {
    id: 'pores',
    label: 'Pore visibility',
    weights: {
      poreDensityNose: 0.32,
      poreSizeNose: 0.24,
      poreDensityCheek: 0.22,
      poreCoverageTZone: 0.16,
      shineTZone: 0.06,
    },
    offset: -0.04,
    regions: ['nose', 'cheekLeft', 'cheekRight'],
    detail: () => 'Small dark openings at pore scale, counted per unit of face.',
  },
  {
    id: 'unevenTone',
    label: 'Uneven tone',
    weights: {
      spotDensity: 0.3,
      spotContrast: 0.22,
      lightnessSpread: 0.2,
      melaninSpreadCheek: 0.16,
      spotSizeMean: 0.12,
      evenness: -0.2,
    },
    offset: 0.02,
    regions: ['cheekLeft', 'cheekRight', 'forehead'],
    detail: () => 'Discrete marks plus overall lightness spread across the face.',
  },
  {
    id: 'darkCircles',
    label: 'Dark circles',
    // Colour, not shape. The shape half is `eyeBags`, and keeping them apart is
    // what lets the routine recommend something for one and nothing for the other.
    weights: {
      underEyeDarkness: 0.42,
      underEyePigment: 0.22,
      underEyeVascular: 0.22,
      underEyeAsymmetry: 0.08,
      eyebagShadow: 0.06,
    },
    offset: -0.04,
    regions: ['periorbitalLeft', 'periorbitalRight'],
    detail: (vector) => {
      const pigment = vector.underEyePigment;
      const vascular = vector.underEyeVascular;
      if (pigment > vascular * 1.3) return 'Mostly pigment: the darkness holds its colour.';
      if (vascular > pigment * 1.3) return 'Mostly vascular: blue-toned, and it moves with sleep.';
      return 'Mixed pigment and vascular, measured against the cheek below.';
    },
  },
  {
    id: 'eyeBags',
    label: 'Under-eye puffiness',
    weights: {
      eyebagShadow: 0.4,
      eyebagSharpness: 0.3,
      underEyeLineDensity: 0.14,
      underEyeDarkness: 0.16,
    },
    offset: -0.06,
    regions: ['periorbitalLeft', 'periorbitalRight'],
    detail: () => 'A luminance dip with a defined lower edge — the shadow a convexity casts.',
  },
  {
    id: 'foreheadLines',
    label: 'Forehead lines',
    weights: {
      lineForeheadDensity: 0.34,
      lineForeheadLongest: 0.26,
      // Alignment is the check on the other two: real forehead lines run across.
      lineForeheadAlignment: 0.22,
      lineGlabella: 0.18,
    },
    offset: -0.05,
    regions: ['forehead', 'glabella'],
    detail: (vector) =>
      vector.lineForeheadAlignment > 0.55
        ? 'Horizontal lines running across the forehead.'
        : 'Some line structure, but not running the way forehead lines run.',
  },
  {
    id: 'crowsFeet',
    label: "Crow's feet",
    weights: {
      lineCrowsFeet: 0.44,
      lineCrowsFeetLongest: 0.32,
      underEyeLineDensity: 0.14,
      lineUnderEye: 0.1,
    },
    offset: -0.05,
    regions: ['crowsFeetLeft', 'crowsFeetRight'],
    detail: () => 'Radiating lines at the outer eye corner.',
  },
  {
    id: 'smileLines',
    label: 'Smile lines',
    weights: { lineNasolabial: 0.46, nasolabialDepth: 0.34, linePerioral: 0.2 },
    offset: -0.08,
    regions: ['nasolabialLeft', 'nasolabialRight', 'perioral'],
    detail: () => 'Depth and reach of the fold from the nose to the mouth corner.',
  },
  {
    id: 'firmness',
    label: 'Loss of definition',
    // Inverted: a crisp jawline scores low. Flagged everywhere as a proxy —
    // it moves with head angle, so only the trend under a fixed protocol means
    // anything.
    weights: {
      jawlineDefinition: -0.5,
      nasolabialDepth: 0.28,
      lineNasolabial: 0.14,
      linePerioral: 0.08,
    },
    offset: 0.5,
    regions: ['jawLeft', 'jawRight', 'chin'],
    detail: () => 'Edge contrast along the jaw. A proxy, and sensitive to head angle.',
  },
];

export const SIGN_LABEL: Record<SignId, string> = Object.fromEntries(
  DEFINITIONS.map((definition) => [definition.id, definition.label]),
) as Record<SignId, string>;

export interface SignInput {
  readonly vector: FeatureVector;
  readonly missing: readonly FeatureId[];
  /** Frame quality 0..1 from the capture assessment, folded into confidence. */
  readonly frameQuality: number;
}

/**
 * Score every sign.
 *
 * Confidence is the part that earns its keep: a sign whose features were mostly
 * unmeasurable in this frame comes back with a low confidence rather than a
 * confident middling number, and the readout shows the difference. The three
 * things that lower it are missing features, a poor frame, and — for anything
 * positioned relative to the eyes — low landmark confidence.
 */
export function scoreSigns(input: SignInput): SignScore[] {
  const missing = new Set(input.missing);

  return DEFINITIONS.map((definition) => {
    const entries = Object.entries(definition.weights) as [FeatureId, number][];

    let total = definition.offset;
    let weightPresent = 0;
    let weightTotal = 0;
    const contributions: { id: FeatureId; amount: number }[] = [];

    for (const [id, weight] of entries) {
      const value = input.vector[id];
      const contribution = weight * value;
      total += contribution;
      weightTotal += Math.abs(weight);
      if (!missing.has(id)) weightPresent += Math.abs(weight);
      contributions.push({ id, amount: Math.abs(contribution) });
    }

    contributions.sort((a, b) => b.amount - a.amount);
    const severity = Math.round(clamp01(total) * 100);

    const coverage = weightTotal === 0 ? 0 : weightPresent / weightTotal;
    // Landmark quality only matters for signs positioned off the eyes; every
    // definition here that uses a periorbital feature is one of those.
    const needsLandmarks = definition.regions.some(
      (region) => region.startsWith('periorbital') || region.startsWith('crowsFeet'),
    );
    const landmark = needsLandmarks ? input.vector.landmarkConfidence : 1;
    const cast = 1 - input.vector.colourCast * 0.4;

    const confidence = clamp01(
      coverage * 0.45 + input.frameQuality * 0.3 + landmark * 0.15 + cast * 0.1,
    );

    return {
      id: definition.id,
      label: definition.label,
      severity,
      band: bandFor(severity),
      confidence: Number(confidence.toFixed(3)),
      detail: definition.detail(input.vector, severity),
      regions: definition.regions,
      drivers: contributions.slice(0, 3).map((entry) => entry.id),
    };
  });
}

/**
 * The lowest confidence a reading can have and still be presented as something
 * to act on.
 *
 * The floor exists because some signs invert their driver — "loss of
 * definition" is high when jawline contrast is low — so a frame that could not
 * measure the driver produces a mid-range severity from no information at all.
 * Severity alone would then rank that above a real finding. Below this it is
 * still shown in the full list, with its confidence, but it is not offered as a
 * priority and nothing is recommended for it.
 */
export const MINIMUM_ACTIONABLE_CONFIDENCE = 0.35;

/**
 * The signs worth showing first: severity weighted by confidence, so a marked
 * reading from a frame that could barely see the region does not outrank a
 * moderate one that was measured cleanly.
 */
export function rankSigns(scores: readonly SignScore[], limit = 5): SignScore[] {
  return [...scores]
    .filter((score) => score.band !== 'clear' && score.confidence >= MINIMUM_ACTIONABLE_CONFIDENCE)
    .sort((a, b) => b.severity * b.confidence - a.severity * a.confidence)
    .slice(0, limit);
}

export function signById(scores: readonly SignScore[], id: SignId): SignScore | undefined {
  return scores.find((score) => score.id === id);
}

export function severityOf(scores: readonly SignScore[], id: SignId): number {
  return signById(scores, id)?.severity ?? 0;
}

/** Human phrasing for the driver list under a sign row. */
export function describeDrivers(drivers: readonly FeatureId[]): string {
  return drivers.map((id) => FEATURE_META[id].label.toLowerCase()).join(', ');
}

/** Where a sign was measured, for the region map on the readout. */
export function describeRegions(regions: readonly RegionId[]): string {
  return regions.map((region) => REGION_LABEL[region]).join(', ');
}

function percentOf(fraction: number): string {
  return `${Math.round(clamp01(fraction) * 100)}%`;
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}
