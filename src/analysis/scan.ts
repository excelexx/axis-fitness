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

import { deriveValues } from '../domain/metrics';
import type { MetricId, ModuleId } from '../domain/types';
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
}

export interface AnalyseOptions {
  readonly module: ModuleId;
  readonly frames: readonly CapturedFrame[];
  /** Yesterday's frames, for alignment and the lighting delta. */
  readonly reference?: readonly Raster[];
  readonly calibration?: Calibration | undefined;
}

export function analyseScan({
  module,
  frames,
  reference,
  calibration,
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
    module === 'body' ? analyseBody(frames, calibration, warnings) : analyseFace(frames, warnings);

  return {
    values: deriveValues(result.values),
    confidence: result.measured ? confidence : Math.min(confidence, 0.25),
    lightDelta: light,
    warnings,
    measured: result.measured,
    ...(result.zones ? { zones: result.zones } : {}),
  };
}

function analyseBody(
  frames: readonly CapturedFrame[],
  calibration: Calibration | undefined,
  warnings: string[],
): { values: Partial<Record<MetricId, number>>; measured: boolean; zones?: ZoneCounts } {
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

function analyseFace(
  frames: readonly CapturedFrame[],
  warnings: string[],
): { values: Partial<Record<MetricId, number>>; measured: boolean; zones?: ZoneCounts } {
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

  return {
    values: {
      lesionCount: Math.round(average((m) => m.lesionCount)),
      rednessIndex: Math.round(average((m) => m.rednessIndex)),
      pihCoverage: round1(average((m) => m.pihCoverage)),
      textureUniformity: Math.round(average((m) => m.textureUniformity)),
    },
    measured: true,
    ...(front ? { zones: front.zones } : {}),
  };
}

function round1(value: number): number {
  return Math.round(value * 10) / 10;
}
