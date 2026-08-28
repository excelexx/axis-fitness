/**
 * Skin measurement from a single frame, on device, with no model involved.
 *
 * Four numbers, each from a well-understood image operation:
 *
 *   lesion count      blobs in the high-pass of the redness channel, size-gated
 *                     so pores are excluded and shadows are not counted
 *   redness index     mean redness over skin, normalised 0..100
 *   PIH coverage      share of skin measurably darker than its neighbourhood
 *   texture uniformity inverse of high-pass luma energy over skin, 0..100
 *
 * These are photographic measurements, not clinical ones. What makes them
 * useful is that they are computed the same way every day, so the trend is
 * real even where the absolute value is only an index. The README says this
 * plainly, and so does the app.
 */

import {
  blur3,
  connectedComponents,
  type Component,
  downscale,
  luma,
  mean,
  redness,
  standardDeviation,
  type Raster,
} from './pixels';

export interface ZoneCounts {
  readonly forehead: number;
  readonly cheeks: number;
  readonly nose: number;
  readonly jaw: number;
}

export interface FaceFrameMeasurement {
  readonly found: boolean;
  readonly lesionCount: number;
  /**
   * Lesions split by region. The split is geometric — the skin area's bounding
   * box divided into forehead / cheeks / nose / jaw — because real zone mapping
   * needs facial landmarks, and a landmark model is exactly the dependency this
   * app does without. Stated as an approximation in the UI for that reason.
   */
  readonly zones: ZoneCounts;
  readonly rednessIndex: number;
  readonly pihCoverage: number;
  readonly textureUniformity: number;
  /** Share of the frame classified as skin — under ~8% there is no face here. */
  readonly skinCoverage: number;
}

const WORKING_WIDTH = 384;
const MIN_SKIN_COVERAGE = 0.08;

/**
 * YCbCr skin gate. Chosen over an RGB rule because chrominance separates skin
 * from background across a much wider range of lighting and skin tones, which
 * is the whole reason the capture screen normalises colour rather than
 * demanding one lighting setup.
 */
export function skinMask(raster: Raster): Uint8Array {
  const { width, height, data } = raster;
  const mask = new Uint8Array(width * height);
  for (let i = 0, p = 0; i < mask.length; i += 1, p += 4) {
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    const y = 0.299 * r + 0.587 * g + 0.114 * b;
    const cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b;
    const cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b;
    mask[i] = y > 40 && cb >= 77 && cb <= 130 && cr >= 133 && cr <= 180 ? 1 : 0;
  }
  return mask;
}

export function measureFaceFrame(raster: Raster): FaceFrameMeasurement {
  const working = downscale(raster, WORKING_WIDTH);
  const { width, height } = working;
  const mask = skinMask(working);

  let skinPixels = 0;
  for (let i = 0; i < mask.length; i += 1) skinPixels += mask[i] ?? 0;
  const skinCoverage = mask.length === 0 ? 0 : skinPixels / mask.length;
  if (skinCoverage < MIN_SKIN_COVERAGE) {
    return {
      found: false,
      lesionCount: 0,
      zones: { forehead: 0, cheeks: 0, nose: 0, jaw: 0 },
      rednessIndex: 0,
      pihCoverage: 0,
      textureUniformity: 0,
      skinCoverage,
    };
  }

  const red = redness(working);
  const grey = luma(working);
  const redBase = blur3(blur3(red, width, height), width, height);
  const greyBase = blur3(blur3(grey, width, height), width, height);

  // --- redness index -------------------------------------------------------
  const skinRedness: number[] = [];
  const skinLuma: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    skinRedness.push(red[i] ?? 0);
    skinLuma.push(grey[i] ?? 0);
  }
  // 60 units of red excess is a thoroughly inflamed face; that anchors the top.
  const rednessIndex = clamp(Math.round((mean(skinRedness) / 60) * 100), 0, 100);

  // --- lesions -------------------------------------------------------------
  const highPass = new Float32Array(red.length);
  for (let i = 0; i < red.length; i += 1) highPass[i] = (red[i] ?? 0) - (redBase[i] ?? 0);
  const skinHighPass = collect(highPass, mask);
  const lesionThreshold = mean(skinHighPass) + 2.2 * standardDeviation(skinHighPass);

  const lesionMask = new Uint8Array(mask.length);
  for (let i = 0; i < mask.length; i += 1) {
    lesionMask[i] = mask[i] === 1 && (highPass[i] ?? 0) > lesionThreshold ? 1 : 0;
  }
  // Size gate in pixels at the working resolution: smaller is a pore or noise,
  // larger is a shadow or a whole cheek catching the light.
  const minArea = Math.max(2, Math.round(skinPixels * 0.00004));
  const maxArea = Math.round(skinPixels * 0.01);
  const lesions = connectedComponents(lesionMask, width, height, minArea).filter(
    (component) => component.area <= maxArea,
  );
  const lesionCount = lesions.length;
  const zones = zoneCounts(lesions, skinBounds(mask, width, height));

  // --- post-inflammatory hyperpigmentation ---------------------------------
  const lumaSpread = standardDeviation(skinLuma);
  const darkThreshold = Math.max(6, lumaSpread * 0.8);
  let darkPixels = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    if ((greyBase[i] ?? 0) - (grey[i] ?? 0) > darkThreshold) darkPixels += 1;
  }
  const pihCoverage = round1((darkPixels / skinPixels) * 100);

  // --- texture -------------------------------------------------------------
  const greyHighPass = new Float32Array(grey.length);
  for (let i = 0; i < grey.length; i += 1) greyHighPass[i] = (grey[i] ?? 0) - (greyBase[i] ?? 0);
  const roughness = standardDeviation(collect(greyHighPass, mask));
  // 12 units of high-pass energy is a visibly rough surface at this resolution.
  const textureUniformity = clamp(Math.round(100 - (roughness / 12) * 100), 0, 100);

  return {
    found: true,
    lesionCount,
    zones,
    rednessIndex,
    pihCoverage,
    textureUniformity,
    skinCoverage,
  };
}

interface Bounds {
  readonly minX: number;
  readonly maxX: number;
  readonly minY: number;
  readonly maxY: number;
}

function skinBounds(mask: Uint8Array, width: number, height: number): Bounds {
  let minX = width;
  let maxX = 0;
  let minY = height;
  let maxY = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
  }
  return { minX, maxX, minY, maxY };
}

function zoneCounts(lesions: readonly Component[], bounds: Bounds): ZoneCounts {
  const counts = { forehead: 0, cheeks: 0, nose: 0, jaw: 0 };
  const spanX = Math.max(1, bounds.maxX - bounds.minX);
  const spanY = Math.max(1, bounds.maxY - bounds.minY);

  for (const lesion of lesions) {
    const u = ((lesion.minX + lesion.maxX) / 2 - bounds.minX) / spanX;
    const v = ((lesion.minY + lesion.maxY) / 2 - bounds.minY) / spanY;
    if (v < 0.28) counts.forehead += 1;
    else if (v >= 0.68) counts.jaw += 1;
    else if (Math.abs(u - 0.5) < 0.12) counts.nose += 1;
    else counts.cheeks += 1;
  }
  return counts;
}

function collect(values: Float32Array, mask: Uint8Array): number[] {
  const out: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] === 1) out.push(values[i] ?? 0);
  }
  return out;
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

function round1(value: number): number {
  return Math.round(value * 10) / 10;
}
