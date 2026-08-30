/**
 * Turns a set of captured frames into a scan: the measurements, the confidence
 * the readout shows, and the warnings the capture screen surfaces.
 *
 * This is where the honesty rules live. If the frames cannot be measured, the
 * scan records that rather than a number. If there is no calibration, the
 * absolute centimetre values are withheld and only the scale-free ratios are
 * reported — because a ratio is genuinely computable from a photograph and a
 * circumference in centimetres is not.
 */

import { analyseFace, type FaceAnalysis } from '../face/analyse';
import type { ModelWeights } from '../face/model/classifier';
import type { RoutinePreferences } from '../face/routine';
import { deriveValues } from '../domain/metrics';
import { FEATURE_IDS } from '../face/featureSchema';
import type { FaceSignId, MetricId, ModuleId, StoredFaceProfile } from '../domain/types';
import { circumferenceFromWidth, measureBodyFrame, type Calibration } from './body';
import { measureFaceFrame, type ZoneCounts } from './face';
import type { Raster } from './pixels';
import { assessFrame, lightDelta } from './quality';

export interface CapturedFrame {
  readonly pose: string;
  readonly raster: Raster;
  /** Encoded bytes to persist — already re-encoded, so EXIF and GPS are gone. */
  readonly encoded?: Uint8Array;
  readonly mimeType?: string;
}

export interface ScanAnalysis {
  readonly values: Partial<Record<MetricId, number>>;
  readonly confidence: number;
  readonly lightDelta: number;
  /** Empty when the capture was clean; each entry is shown to the user verbatim. */
  readonly warnings: readonly string[];
  readonly zones?: ZoneCounts;
  /** True when at least one frame produced a usable measurement. */
  readonly measured: boolean;
  /**
   * Face module only: the full skin analysis, for the screen that shows it.
   * Not persisted whole — `profile` is the part that goes into the vault.
   */
  readonly face?: FaceAnalysis;
  readonly profile?: StoredFaceProfile;
}

export interface AnalyseOptions {
  readonly module: ModuleId;
  readonly frames: readonly CapturedFrame[];
  /** Yesterday's frames, for alignment and the lighting delta. */
  readonly reference?: readonly Raster[];
  readonly calibration?: Calibration | undefined;
  /** Face module only: shapes the routine the analysis returns. */
  readonly preferences?: RoutinePreferences | undefined;
  /**
   * Face module only: the model to classify with. Omitted means the seed
   * weights; the store passes a personalised model once the user has corrected
   * enough readings for one to exist.
   */
  readonly model?: ModelWeights | undefined;
}

export function analyseScan({
  module,
  frames,
  reference,
  calibration,
  preferences,
  model,
}: AnalyseOptions): ScanAnalysis {
  if (frames.length === 0) {
    return {
      values: {},
      confidence: 0,
      lightDelta: 0,
      warnings: ['No frames captured.'],
      measured: false,
    };
  }

  const warnings: string[] = [];
  const qualities = frames.map((frame, index) =>
    assessFrame(frame.raster, reference?.[index] ?? reference?.[0]),
  );
  const confidence = qualities.reduce((sum, q) => sum + q.confidence, 0) / qualities.length;

  const firstReference = reference?.[0];
  const firstFrame = frames[0];
  const light = firstReference && firstFrame ? lightDelta(firstFrame.raster, firstReference) : 0;

  for (const [index, quality] of qualities.entries()) {
    const pose = frames[index]?.pose ?? `frame ${index + 1}`;
    if (quality.sharpness < 0.3)
      warnings.push(`The ${pose} frame is soft — hold still or add light.`);
    if (quality.exposure < 55) warnings.push(`The ${pose} frame is under-exposed.`);
    if (quality.exposure > 205) warnings.push(`The ${pose} frame is blown out.`);
    if (reference && quality.alignment < 0.7) {
      warnings.push(`The ${pose} frame does not line up with yesterday's.`);
    }
  }
  if (Math.abs(light) > 25) {
    warnings.push(`Light is ${light > 0 ? 'up' : 'down'} ${Math.abs(light)}% on yesterday.`);
  }

  const result =
    module === 'body'
      ? analyseBody(frames, calibration, warnings)
      : analyseSkin(frames, warnings, preferences, model);

  return {
    values: deriveValues(result.values),
    confidence: result.measured ? confidence : Math.min(confidence, 0.25),
    lightDelta: light,
    warnings,
    measured: result.measured,
    ...(result.zones ? { zones: result.zones } : {}),
    ...(result.face ? { face: result.face } : {}),
    ...(result.profile ? { profile: result.profile } : {}),
  };
}

interface ModuleResult {
  values: Partial<Record<MetricId, number>>;
  measured: boolean;
  zones?: ZoneCounts;
  face?: FaceAnalysis;
  profile?: StoredFaceProfile;
}

function analyseBody(
  frames: readonly CapturedFrame[],
  calibration: Calibration | undefined,
  warnings: string[],
): ModuleResult {
  // The capture flow shoots the rear frame for calves and the front for waist
  // and shoulders, exactly as the empty-state instructions describe.
  const rear = frames.find((frame) => frame.pose.includes('rear')) ?? frames[0];
  const front = frames.find((frame) => frame.pose.includes('front')) ?? frames[0];
  if (!rear || !front) return { values: {}, measured: false };

  const rearMeasurement = measureBodyFrame(rear.raster);
  const frontMeasurement = measureBodyFrame(front.raster);

  if (!rearMeasurement.found && !frontMeasurement.found) {
    warnings.push('No subject found in frame — stand further from the background.');
    return { values: {}, measured: false };
  }

  const values: Partial<Record<MetricId, number>> = {};
  if (!calibration) {
    warnings.push('Not calibrated: showing ratios only. Add one tape measurement in Settings.');
    // Ratios are scale-free, so they are still honest without a calibration.
    // They are expressed through the same derived metrics by handing the derive
    // step raw widths — the units cancel.
    if (rearMeasurement.found && frontMeasurement.found && frontMeasurement.widths.waist > 0) {
      values.calfLeft = rearMeasurement.widths.calf;
      values.calfRight = rearMeasurement.widths.calf;
      values.waist = frontMeasurement.widths.waist;
      values.shoulder = frontMeasurement.widths.shoulder;
      return { values, measured: true };
    }
    return { values, measured: false };
  }

  const cm = (pixels: number): number => pixels / calibration.pixelsPerCm;
  if (rearMeasurement.found) {
    const calf = round1(circumferenceFromWidth(cm(rearMeasurement.widths.calf), 'calf'));
    values.calfLeft = calf;
    values.calfRight = calf;
  }
  if (frontMeasurement.found) {
    values.waist = round1(circumferenceFromWidth(cm(frontMeasurement.widths.waist), 'waist'));
    values.shoulder = round1(
      circumferenceFromWidth(cm(frontMeasurement.widths.shoulder), 'shoulder'),
    );
  }
  return { values, measured: true };
}

/**
 * The face module, in two layers.
 *
 * The original four measurements stay exactly as they were — lesion count,
 * redness, PIH, texture — because there is history charted against them and
 * changing how they are computed would put a step in every user's trend that
 * was an artefact of an upgrade.
 *
 * On top of that, the full skin analysis in `src/face` runs and contributes the
 * newer metrics plus the profile the skin screen reads. If it declines the
 * frames — makeup, a filter, a soft photograph — its warning is surfaced and
 * the legacy four are still recorded, because they degrade honestly where the
 * skin-typing does not.
 */
function analyseSkin(
  frames: readonly CapturedFrame[],
  warnings: string[],
  preferences: RoutinePreferences | undefined,
  model: ModelWeights | undefined,
): ModuleResult {
  const measurements = frames.map((frame) => measureFaceFrame(frame.raster));
  const usable = measurements.filter((measurement) => measurement.found);
  if (usable.length === 0) {
    warnings.push('No skin found in frame — fill more of the viewfinder with your face.');
    return { values: {}, measured: false };
  }

  // The front frame carries the zone map; side frames see different areas, so
  // counting across all three would double-count the same lesion.
  const front = usable[0];
  const average = (pick: (m: (typeof usable)[number]) => number): number =>
    usable.reduce((sum, measurement) => sum + pick(measurement), 0) / usable.length;

  const values: Partial<Record<MetricId, number>> = {
    lesionCount: Math.round(average((m) => m.lesionCount)),
    rednessIndex: Math.round(average((m) => m.rednessIndex)),
    pihCoverage: round1(average((m) => m.pihCoverage)),
    textureUniformity: Math.round(average((m) => m.textureUniformity)),
  };

  const analysis = analyseFace({
    frames: frames.map((frame) => ({ pose: frame.pose, raster: frame.raster })),
    ...(preferences ? { preferences } : {}),
    ...(model ? { model } : {}),
  });

  if (!analysis.measured) {
    // The skin analysis is stricter than the legacy measurement — it refuses
    // frames the four numbers above can still be taken from. Report why, keep
    // what is honest, and record no profile.
    for (const finding of analysis.reliability) {
      if (finding.blocking) warnings.push(finding.message);
    }
    return { values, measured: true, ...(front ? { zones: front.zones } : {}) };
  }

  const severity = (id: Parameters<typeof severityFrom>[1]): number =>
    severityFrom(analysis.signs, id);

  values.oilinessIndex = severity('oiliness');
  values.drynessIndex = severity('dryness');
  values.poreVisibility = severity('pores');
  values.darkCircleIndex = severity('darkCircles');
  values.eyeBagIndex = severity('eyeBags');
  values.evennessIndex = 100 - severity('unevenTone');
  values.reactivityIndex = severity('sensitivity');
  // One line number rather than three: the three areas move together, and a
  // dashboard tile per wrinkle location is more precision than the measurement
  // supports.
  values.lineIndex = Math.round(
    (severity('foreheadLines') + severity('crowsFeet') + severity('smileLines')) / 3,
  );

  for (const finding of analysis.reliability) {
    if (!finding.blocking) warnings.push(finding.message);
  }

  const severities: StoredFaceProfile['severities'] = {};
  for (const sign of analysis.signs) severities[sign.id] = sign.severity;

  const profile: StoredFaceProfile = {
    code: analysis.skinType?.code ?? '????',
    primary: analysis.skinType?.primary ?? 'normal',
    confidence: analysis.skinType?.primaryConfidence ?? 0,
    severities,
    features: FEATURE_IDS.map((id) => Number(analysis.vector[id].toFixed(4))),
  };

  return {
    values,
    measured: true,
    face: analysis,
    profile,
    ...(front ? { zones: front.zones } : {}),
  };
}

function severityFrom(
  signs: readonly { id: FaceSignId; severity: number }[],
  id: FaceSignId,
): number {
  return signs.find((sign) => sign.id === id)?.severity ?? 0;
}

function round1(value: number): number {
  return Math.round(value * 10) / 10;
}
