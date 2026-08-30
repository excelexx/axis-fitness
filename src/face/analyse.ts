/**
 * The face pipeline, end to end.
 *
 *   frames -> locate face -> build regions -> extract features
 *          -> merge across frames
 *          -> reliability gate
 *          -> model -> skin type
 *          -> signs -> routine
 *          -> narrative
 *
 * Two design decisions carry most of the weight here.
 *
 * **Merging, not picking.** The capture flow shoots three angles. A front frame
 * sees both cheeks poorly and the nose well; a three-quarter frame is the
 * opposite. Rather than choose one frame and discard two thirds of the
 * information, each feature is averaged over the frames that could actually
 * measure it, weighted by how much that frame should be trusted. A feature no
 * frame could measure stays missing and the model is told so.
 *
 * **The gate comes before the model.** Makeup, filters and soft focus all make
 * skin measure better than it is. Running the model anyway and adding a warning
 * would still put a skin type and a shopping list on the screen, and that is
 * what people would read. So the gate returns first, with nothing else.
 */

import { assessFrame } from '../analysis/quality';
import type { StoredFaceProfile } from '../domain/types';
import type { Raster } from '../analysis/pixels';
import { FEATURE_IDS, emptyVector, type FeatureId, type FeatureVector } from './featureSchema';
import { extractFeatures, toArray, type RegionReading } from './features';
import { locateFace, type FaceGeometry } from './geometry';
import { buildRegions, REGION_LABEL, type RegionId } from './regions';
import {
  deserialiseModel,
  predictAll,
  type ModelPrediction,
  type ModelWeights,
} from './model/classifier';
import { SEED_WEIGHTS, WEIGHTS_INPUT_SIZE } from './model/weights';
import { rankSigns, scoreSigns, severityOf, type SignScore } from './signs';
import { resolveSkinType, type SkinTypeResult } from './skinType';
import {
  DEFAULT_PREFERENCES,
  buildRoutine,
  type Routine,
  type RoutinePreferences,
} from './routine';
import {
  assessReliability,
  isBlocked,
  referralsFor,
  type ReliabilityFinding,
  type Referral,
} from './safety';

/**
 * The seed model, deserialised once.
 *
 * The length check is not ceremony: the feature order is the model's input
 * contract, and a mismatch between a rebuilt extractor and stale weights would
 * silently read every column wrong. Better to fail loudly at module load.
 */
const EXPECTED_INPUTS: number = WEIGHTS_INPUT_SIZE;
const ACTUAL_INPUTS: number = FEATURE_IDS.length;
if (EXPECTED_INPUTS !== ACTUAL_INPUTS) {
  throw new Error(
    `Model weights expect ${EXPECTED_INPUTS} features but the extractor produces ${ACTUAL_INPUTS}. Re-run \`npm run train:skin\`.`,
  );
}

let seedModel: ModelWeights | null = null;

export function seedWeights(): ModelWeights {
  seedModel ??= deserialiseModel(SEED_WEIGHTS);
  return seedModel;
}

export interface FaceFrameInput {
  readonly pose: string;
  readonly raster: Raster;
}

export interface FrameOutcome {
  readonly pose: string;
  readonly found: boolean;
  readonly quality: number;
  readonly sharpness: number;
  readonly landmarkConfidence: number;
  readonly regionsUsed: number;
}

export interface FaceAnalysis {
  readonly measured: boolean;
  /** Set when the reliability gate refused the frames. */
  readonly blocked: boolean;
  readonly reliability: readonly ReliabilityFinding[];
  readonly frames: readonly FrameOutcome[];

  readonly vector: FeatureVector;
  readonly missing: readonly FeatureId[];
  readonly prediction: ModelPrediction | null;
  readonly skinType: SkinTypeResult | null;
  readonly signs: readonly SignScore[];
  readonly priorities: readonly SignScore[];
  readonly routine: Routine | null;
  readonly referrals: readonly Referral[];
  readonly regions: Partial<Record<RegionId, RegionReading>>;
  readonly regionsUsed: readonly RegionId[];

  readonly headline: string;
  readonly summary: string;
  /** 0..1 — how much of this reading the frames actually supported. */
  readonly confidence: number;
}

export interface AnalyseFaceOptions {
  readonly frames: readonly FaceFrameInput[];
  readonly preferences?: RoutinePreferences;
  /** A personalised model, when the user has corrected enough readings. */
  readonly model?: ModelWeights;
}

export function analyseFace({
  frames,
  preferences = DEFAULT_PREFERENCES,
  model,
}: AnalyseFaceOptions): FaceAnalysis {
  if (frames.length === 0) return empty('No frames captured.');

  const perFrame = frames.map((frame) => {
    const geometry = locateFace(frame.raster);
    const assessment = assessFrame(frame.raster);
    const quality = assessment.confidence;
    const sharpness = assessment.sharpness;
    if (!geometry.found) {
      return { frame, geometry, quality, sharpness, extraction: null };
    }
    const regions = buildRegions(geometry);
    return { frame, geometry, quality, sharpness, extraction: extractFeatures(geometry, regions) };
  });

  const outcomes: FrameOutcome[] = perFrame.map((entry) => ({
    pose: entry.frame.pose,
    found: entry.geometry.found,
    quality: Number(entry.quality.toFixed(3)),
    sharpness: Number(entry.sharpness.toFixed(3)),
    landmarkConfidence: Number(entry.geometry.confidence.toFixed(3)),
    regionsUsed: entry.extraction?.regionsUsed.length ?? 0,
  }));

  const usable = perFrame.filter(
    (entry): entry is typeof entry & { extraction: NonNullable<typeof entry.extraction> } =>
      entry.extraction !== null,
  );
  if (usable.length === 0) {
    return {
      ...empty('No face found in any frame — fill more of the viewfinder and face the camera.'),
      frames: outcomes,
    };
  }

  const merged = mergeFrames(usable);
  const frameQuality = usable.reduce((sum, entry) => sum + entry.quality, 0) / usable.length;
  // The sharpest frame, not the mean: one good angle is enough to measure
  // texture from, and averaging in a soft one would refuse a usable scan.
  const sharpness = Math.max(...usable.map((entry) => entry.sharpness));

  const reliability = assessReliability(
    merged.vector,
    { quality: frameQuality, sharpness },
    merged.regionsUsed.length,
  );
  if (isBlocked(reliability)) {
    const blocker = reliability.find((finding) => finding.blocking);
    return {
      ...empty(blocker?.message ?? 'This frame cannot be measured.'),
      blocked: true,
      reliability,
      frames: outcomes,
      vector: merged.vector,
      missing: merged.missing,
      regions: merged.regions,
      regionsUsed: merged.regionsUsed,
      headline: 'Scan not usable',
    };
  }

  const input = toArray(merged.vector);
  const prediction = predictAll(model ?? seedWeights(), input);
  const signs = scoreSigns({ vector: merged.vector, missing: merged.missing, frameQuality });
  const skinType = resolveSkinType(prediction, signs);
  const routine = buildRoutine(skinType, signs, preferences);
  const priorities = rankSigns(signs, 5);
  const referrals = referralsFor(signs, merged.vector);

  const confidence = clamp01(
    frameQuality * 0.35 +
      merged.vector.landmarkConfidence * 0.25 +
      (merged.regionsUsed.length / 15) * 0.25 +
      (1 - merged.missing.length / FEATURE_IDS.length) * 0.15,
  );

  return {
    measured: true,
    blocked: false,
    reliability,
    frames: outcomes,
    vector: merged.vector,
    missing: merged.missing,
    prediction,
    skinType,
    signs,
    priorities,
    routine,
    referrals,
    regions: merged.regions,
    regionsUsed: merged.regionsUsed,
    headline: headlineFor(skinType, priorities),
    summary: summaryFor(skinType, priorities, signs, routine),
    confidence: Number(confidence.toFixed(3)),
  };
}

interface UsableFrame {
  readonly geometry: FaceGeometry;
  readonly quality: number;
  readonly sharpness: number;
  readonly extraction: ReturnType<typeof extractFeatures>;
}

interface Merged {
  readonly vector: FeatureVector;
  readonly missing: FeatureId[];
  readonly regions: Partial<Record<RegionId, RegionReading>>;
  readonly regionsUsed: RegionId[];
}

/**
 * Combine several frames into one reading.
 *
 * Each frame's contribution to a feature is weighted by that frame's quality
 * and landmark confidence, and a frame that could not measure the feature
 * contributes nothing at all rather than contributing its fallback. That is the
 * difference between three angles improving a measurement and three angles
 * diluting it towards 0.5.
 */
function mergeFrames(frames: readonly UsableFrame[]): Merged {
  const vector = emptyVector();
  const missing: FeatureId[] = [];

  for (const id of FEATURE_IDS) {
    let weighted = 0;
    let weight = 0;
    for (const frame of frames) {
      if (frame.extraction.missing.includes(id)) continue;
      const w = Math.max(0.05, frame.quality * (0.4 + 0.6 * frame.geometry.confidence));
      weighted += frame.extraction.vector[id] * w;
      weight += w;
    }
    if (weight === 0) {
      vector[id] = 0.5;
      missing.push(id);
    } else {
      vector[id] = weighted / weight;
    }
  }

  // Region readings come from the single frame that saw each region best,
  // not from an average: averaging a well-seen cheek with a foreshortened one
  // is worse than using the good measurement alone.
  const regions: Partial<Record<RegionId, RegionReading>> = {};
  const bestScore = new Map<RegionId, number>();
  for (const frame of frames) {
    const score = frame.quality * frame.geometry.confidence;
    for (const [id, reading] of Object.entries(frame.extraction.regionReadings) as [
      RegionId,
      RegionReading,
    ][]) {
      if (score > (bestScore.get(id) ?? -1)) {
        bestScore.set(id, score);
        regions[id] = reading;
      }
    }
  }

  return { vector, missing, regions, regionsUsed: Object.keys(regions) as RegionId[] };
}

function headlineFor(type: SkinTypeResult, priorities: readonly SignScore[]): string {
  if (type.primaryAbstained) return 'Skin type unclear from this scan';
  const top = priorities[0];
  const label = type.primary === 'normal' ? 'Balanced' : capitalise(type.primary);
  if (!top) return `${label} skin, nothing flagged`;
  return `${label} skin · ${top.label.toLowerCase()} leading`;
}

/**
 * The paragraph under the headline.
 *
 * Written to answer, in order: what type, what is worst, what to do first. That
 * ordering is deliberate — the action is the part people want, and burying it
 * under the explanation is how these readouts get skimmed and ignored.
 */
function summaryFor(
  type: SkinTypeResult,
  priorities: readonly SignScore[],
  signs: readonly SignScore[],
  routine: Routine,
): string {
  const parts: string[] = [];

  parts.push(
    type.name ? `${type.code} — ${type.name.toLowerCase()}.` : `${type.code} — ${type.description}`,
  );

  if (priorities.length === 0) {
    parts.push('Nothing measured above the mild band. Keep the routine you have.');
  } else {
    const named = priorities
      .slice(0, 3)
      .map((sign) => `${sign.label.toLowerCase()} (${sign.severity})`)
      .join(', ');
    parts.push(`Leading: ${named}.`);
  }

  if (routine.barrierFirst) {
    parts.push(
      `Dryness at ${severityOf(signs, 'dryness')} and reactivity at ${severityOf(signs, 'sensitivity')} put every active on hold — barrier first, then re-scan.`,
    );
  } else {
    const first = routine.evening.find((step) => step.phase === 'treat');
    parts.push(
      first
        ? `Start with ${first.ingredient.name.toLowerCase()}, ${first.frequency === 'daily' ? 'nightly' : 'on alternate nights'}, and change nothing else for a fortnight.`
        : 'Cleanser, moisturiser and daily sunscreen cover what was measured. Nothing stronger is warranted.',
    );
  }

  return parts.join(' ');
}

function empty(message: string): FaceAnalysis {
  return {
    measured: false,
    blocked: false,
    reliability: [],
    frames: [],
    vector: emptyVector(),
    missing: [...FEATURE_IDS],
    prediction: null,
    skinType: null,
    signs: [],
    priorities: [],
    routine: null,
    referrals: [],
    regions: {},
    regionsUsed: [],
    headline: 'No reading',
    summary: message,
    confidence: 0,
  };
}

/**
 * Rebuild an analysis from the profile stored with a scan.
 *
 * The vault keeps the feature vector rather than the whole analysis, because
 * the routine depends on preferences that can change and the prose depends on
 * code that will. Everything downstream of the vector is deterministic, so it
 * can simply be recomputed — which also means an improvement to the routine
 * builder immediately applies to every scan already recorded, rather than only
 * to the next one.
 *
 * What cannot be recovered is the per-region map and the frame outcomes: those
 * are properties of photographs that may be gone. They come back empty, and the
 * screen shows the regions as unmeasured rather than inventing them.
 */
export function rebuildAnalysis(
  profile: StoredFaceProfile,
  options: { model?: ModelWeights; preferences?: RoutinePreferences } = {},
): FaceAnalysis {
  if (profile.features.length !== FEATURE_IDS.length) {
    return {
      ...empty(
        'This scan was recorded by an older version of the analysis and cannot be re-read. Scan again to refresh it.',
      ),
      headline: 'Reading unavailable',
    };
  }

  const vector = emptyVector();
  FEATURE_IDS.forEach((id, index) => {
    vector[id] = profile.features[index] ?? 0.5;
  });

  const input = [...profile.features];
  const prediction = predictAll(options.model ?? seedWeights(), input);
  // Frame quality is not stored, so confidence is taken from what the reading
  // itself recorded rather than assumed to have been perfect.
  const frameQuality = clamp01(profile.confidence);
  const signs = scoreSigns({ vector, missing: [], frameQuality });
  const skinType = resolveSkinType(prediction, signs);
  const routine = buildRoutine(skinType, signs, options.preferences ?? DEFAULT_PREFERENCES);
  const priorities = rankSigns(signs, 5);

  return {
    measured: true,
    blocked: false,
    reliability: [],
    frames: [],
    vector,
    missing: [],
    prediction,
    skinType,
    signs,
    priorities,
    routine,
    referrals: referralsFor(signs, vector),
    regions: {},
    regionsUsed: [],
    headline: headlineFor(skinType, priorities),
    summary: summaryFor(skinType, priorities, signs, routine),
    confidence: profile.confidence,
  };
}

/** Region labels in the order the face map draws them, top to bottom. */
export const REGION_MAP_ORDER: readonly RegionId[] = [
  'forehead',
  'glabella',
  'periorbitalLeft',
  'periorbitalRight',
  'crowsFeetLeft',
  'crowsFeetRight',
  'nose',
  'cheekLeft',
  'cheekRight',
  'nasolabialLeft',
  'nasolabialRight',
  'perioral',
  'chin',
  'jawLeft',
  'jawRight',
];

export function regionLabel(id: RegionId): string {
  return REGION_LABEL[id];
}

function capitalise(value: string): string {
  return value.charAt(0).toUpperCase() + value.slice(1);
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}
