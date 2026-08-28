/**
 * Frame quality. The readout shows a confidence percentage; this is where that
 * number actually comes from, rather than being decorative.
 *
 * Three things ruin a measurement from a phone photo: motion blur, bad
 * exposure, and standing somewhere different from yesterday. Each is cheap to
 * measure, and each is reported separately so the capture screen can tell the
 * user which one to fix instead of just saying "low quality".
 */

import { downscale, laplacianVariance, luma, mean, standardDeviation, type Raster } from './pixels';

export interface FrameQuality {
  /** 0..1. Below ~0.35 the frame is visibly soft. */
  readonly sharpness: number;
  /** Mean luma, 0..255. */
  readonly exposure: number;
  /** Fraction of pixels crushed to black or blown to white. */
  readonly clipping: number;
  /** 0..1 overlap with the reference frame's silhouette, when there is one. */
  readonly alignment: number;
  /** The number shown on the readout, 0..1. */
  readonly confidence: number;
}

/** Laplacian variance of a sharp phone photo lands well above this. */
const SHARPNESS_REFERENCE = 260;
const IDEAL_EXPOSURE = 128;

export function assessFrame(raster: Raster, reference?: Raster): FrameQuality {
  const small = downscale(raster, 320);
  const grey = luma(small);

  const sharpness = clamp01(
    laplacianVariance(grey, small.width, small.height) / SHARPNESS_REFERENCE,
  );
  const exposure = mean(grey);

  let clipped = 0;
  for (let i = 0; i < grey.length; i += 1) {
    const value = grey[i] ?? 0;
    if (value <= 4 || value >= 251) clipped += 1;
  }
  const clipping = grey.length === 0 ? 0 : clipped / grey.length;

  const alignment = reference ? alignmentAgainst(small, reference) : 1;

  // Exposure is scored by distance from the middle of the range, since both
  // ends lose the edge detail the width measurement depends on.
  const exposureScore = clamp01(1 - Math.abs(exposure - IDEAL_EXPOSURE) / IDEAL_EXPOSURE);
  const confidence = clamp01(
    0.45 * sharpness + 0.25 * exposureScore + 0.2 * alignment + 0.1 * (1 - clamp01(clipping * 4)),
  );

  return { sharpness, exposure, clipping, alignment, confidence };
}

/**
 * How much the subject sits where it sat yesterday.
 *
 * Compares horizontal occupancy profiles — how far each slice of the frame
 * departs from the background — rather than raw pixels or edge positions. A
 * dense profile resampled to a fixed number of buckets is robust to a change of
 * shirt, a pixel of camera jitter and a different capture resolution, all of
 * which a sparse edge comparison would read as a failed alignment.
 */
export function alignmentAgainst(frame: Raster, reference: Raster): number {
  const a = occupancyProfile(frame);
  const b = occupancyProfile(reference);

  let dot = 0;
  let normA = 0;
  let normB = 0;
  for (let i = 0; i < PROFILE_BUCKETS; i += 1) {
    const x = a[i] ?? 0;
    const y = b[i] ?? 0;
    dot += x * y;
    normA += x * x;
    normB += y * y;
  }
  if (normA === 0 || normB === 0) return 0;
  return clamp01(dot / Math.sqrt(normA * normB));
}

const PROFILE_BUCKETS = 64;

/** Mean departure from the background per horizontal slice, in fixed buckets. */
function occupancyProfile(raster: Raster): Float32Array {
  const working = downscale(raster, 240);
  const grey = luma(working);
  const { width, height } = working;

  // Background level from the frame's own left and right margins.
  const margin = Math.max(1, Math.round(width * 0.05));
  const samples: number[] = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < margin; x += 1) {
      samples.push(grey[y * width + x] ?? 0, grey[y * width + (width - 1 - x)] ?? 0);
    }
  }
  const background = mean(samples);

  const profile = new Float32Array(PROFILE_BUCKETS);
  const counts = new Float32Array(PROFILE_BUCKETS);
  for (let x = 0; x < width; x += 1) {
    const bucket = Math.min(PROFILE_BUCKETS - 1, Math.floor((x / width) * PROFILE_BUCKETS));
    for (let y = 0; y < height; y += 1) {
      profile[bucket] = (profile[bucket] ?? 0) + Math.abs((grey[y * width + x] ?? 0) - background);
      counts[bucket] = (counts[bucket] ?? 0) + 1;
    }
  }
  for (let i = 0; i < PROFILE_BUCKETS; i += 1) {
    const count = counts[i] ?? 0;
    profile[i] = count === 0 ? 0 : (profile[i] ?? 0) / count;
  }
  return profile;
}

/**
 * Exposure change against the previous frame, as a percentage. The capture
 * screen shows this as "light −12%": same room, same time is the whole
 * protocol, and this is how the app can tell the user they have drifted.
 */
export function lightDelta(frame: Raster, previous: Raster): number {
  const now = mean(luma(downscale(frame, 160)));
  const before = mean(luma(downscale(previous, 160)));
  if (before === 0) return 0;
  return Math.round(((now - before) / before) * 100);
}

/** Contrast, used to warn about flat lighting that hides the silhouette edge. */
export function contrast(raster: Raster): number {
  return standardDeviation(luma(downscale(raster, 240)));
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}
