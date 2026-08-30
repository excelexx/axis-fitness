/**
 * Where the face is, and where its parts are, without a landmark model.
 *
 * The original skin measurement split the face into geometric quarters and said
 * so in the UI, because real zone mapping needs landmarks. Everything this file
 * adds — under-eye shadow, crow's feet, nasolabial folds, T-zone shine — is
 * meaningless without knowing where the eyes and mouth actually are, so the
 * quarters are not good enough any more.
 *
 * A 68-point landmark model would be the obvious answer and is exactly the
 * dependency this app does without. What replaces it:
 *
 *   1. skin mask -> morphological close -> largest blob = the face
 *   2. second moments of that blob = centre, axes and roll
 *   3. eyes and mouth from projection profiles inside the blob, because both
 *      are dark, roughly horizontal, and sit in known bands of the face
 *   4. anthropometric fallback when the profiles disagree with each other
 *
 * The result carries `estimated` and `confidence` so the caller can tell a
 * measured landmark from an assumed one, and every downstream sign that leans
 * on landmarks is down-weighted when they are assumed.
 */

import { downscale, luma, mean, type Raster } from '../analysis/pixels';
import { erythemaIndex } from './colour';

export interface Point {
  readonly x: number;
  readonly y: number;
}

export interface Box {
  readonly x: number;
  readonly y: number;
  readonly width: number;
  readonly height: number;
}

export interface FaceGeometry {
  readonly found: boolean;
  /**
   * The downscaled frame every coordinate and mask in this object refers to.
   *
   * Carried rather than left for the caller to reconstruct, because the caller
   * getting it wrong is silent: masks built at this resolution indexed into a
   * full-resolution raster read plausible-looking nonsense rather than
   * throwing. Handing back the exact raster the masks belong to removes the
   * opportunity.
   */
  readonly working: Raster;
  readonly width: number;
  readonly height: number;
  readonly mask: Uint8Array;
  /**
   * Skin pixels only — the gate before the morphological close, intersected
   * with the face blob. Eyes, brows, lips and nostrils are holes in it, so
   * every colour and texture measurement uses this and never `mask`, which has
   * had those holes filled in to make the face one connected shape.
   */
  readonly skinOnly: Uint8Array;
  readonly box: Box;
  readonly centre: Point;
  /** Semi-axes of the fitted ellipse, in pixels. */
  readonly semiMajor: number;
  readonly semiMinor: number;
  /** Roll of the eye line, in degrees; positive tilts the right eye down. */
  readonly roll: number;
  readonly leftEye: Point;
  readonly rightEye: Point;
  readonly mouth: Point;
  readonly noseTip: Point;
  readonly chin: Point;
  /** Distance between eye centres — the natural unit for facial measurements. */
  readonly interocular: number;
  /** True when the landmarks came from proportions rather than from the image. */
  readonly estimated: boolean;
  /** 0..1 confidence in the landmark placement specifically. */
  readonly confidence: number;
  readonly skinCoverage: number;
}

export const WORKING_WIDTH = 448;
const MIN_SKIN_COVERAGE = 0.06;

/**
 * Skin gate, with a fallback for tones the fixed rule misses.
 *
 * The base YCbCr rule is the one the body/skin module already uses. It fails at
 * the dark end, where luma drops under the floor and Cr drifts below the
 * window, so a face can vanish entirely. Rather than widen the window for
 * everyone — which pulls in wood, brick and warm walls — the wide rule is tried
 * only when the strict one found too little to be a face.
 */
export function skinMaskAdaptive(raster: Raster): { mask: Uint8Array; coverage: number } {
  const strict = gate(raster, { minLuma: 40, cbMin: 77, cbMax: 130, crMin: 133, crMax: 180 });
  if (strict.coverage >= MIN_SKIN_COVERAGE) return strict;

  const wide = gate(raster, { minLuma: 18, cbMin: 72, cbMax: 138, crMin: 128, crMax: 190 });
  return wide.coverage > strict.coverage ? wide : strict;
}

interface GateRule {
  readonly minLuma: number;
  readonly cbMin: number;
  readonly cbMax: number;
  readonly crMin: number;
  readonly crMax: number;
}

function gate(raster: Raster, rule: GateRule): { mask: Uint8Array; coverage: number } {
  const { width, height, data } = raster;
  const mask = new Uint8Array(width * height);
  let count = 0;
  for (let i = 0, p = 0; i < mask.length; i += 1, p += 4) {
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    const y = 0.299 * r + 0.587 * g + 0.114 * b;
    const cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b;
    const cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b;
    const skin =
      y > rule.minLuma &&
      cb >= rule.cbMin &&
      cb <= rule.cbMax &&
      cr >= rule.crMin &&
      cr <= rule.crMax;
    if (skin) {
      mask[i] = 1;
      count += 1;
    }
  }
  return { mask, coverage: mask.length === 0 ? 0 : count / mask.length };
}

/** Binary dilation with a plus-shaped kernel, `radius` passes. */
export function dilate(mask: Uint8Array, width: number, height: number, radius = 1): Uint8Array {
  let current = mask;
  for (let pass = 0; pass < radius; pass += 1) {
    const next = new Uint8Array(current.length);
    for (let y = 0; y < height; y += 1) {
      for (let x = 0; x < width; x += 1) {
        const i = y * width + x;
        if (current[i] === 1) {
          next[i] = 1;
          continue;
        }
        const up = y > 0 ? current[i - width] : 0;
        const down = y < height - 1 ? current[i + width] : 0;
        const left = x > 0 ? current[i - 1] : 0;
        const right = x < width - 1 ? current[i + 1] : 0;
        next[i] = up === 1 || down === 1 || left === 1 || right === 1 ? 1 : 0;
      }
    }
    current = next;
  }
  return current;
}

export function erode(mask: Uint8Array, width: number, height: number, radius = 1): Uint8Array {
  let current = mask;
  for (let pass = 0; pass < radius; pass += 1) {
    const next = new Uint8Array(current.length);
    for (let y = 0; y < height; y += 1) {
      for (let x = 0; x < width; x += 1) {
        const i = y * width + x;
        if (current[i] !== 1) continue;
        const up = y > 0 ? current[i - width] : 1;
        const down = y < height - 1 ? current[i + width] : 1;
        const left = x > 0 ? current[i - 1] : 1;
        const right = x < width - 1 ? current[i + 1] : 1;
        next[i] = up === 1 && down === 1 && left === 1 && right === 1 ? 1 : 0;
      }
    }
    current = next;
  }
  return current;
}

/** Close = dilate then erode. Fills the eye and mouth holes so the blob is one face. */
export function close(mask: Uint8Array, width: number, height: number, radius: number): Uint8Array {
  return erode(dilate(mask, width, height, radius), width, height, radius);
}

/**
 * Largest 4-connected blob, returned as a mask rather than a bounding box —
 * a box would include the background either side of a tilted head.
 */
export function largestBlob(
  mask: Uint8Array,
  width: number,
  height: number,
): { mask: Uint8Array; area: number } {
  const labels = new Int32Array(mask.length).fill(-1);
  const stack: number[] = [];
  let best = -1;
  let bestArea = 0;
  let label = 0;

  for (let start = 0; start < mask.length; start += 1) {
    if (mask[start] !== 1 || labels[start] !== -1) continue;
    labels[start] = label;
    stack.length = 0;
    stack.push(start);
    let area = 0;

    while (stack.length > 0) {
      const index = stack.pop() ?? 0;
      area += 1;
      const x = index % width;
      const y = (index - x) / width;
      if (x > 0) visit(index - 1);
      if (x < width - 1) visit(index + 1);
      if (y > 0) visit(index - width);
      if (y < height - 1) visit(index + width);
    }

    if (area > bestArea) {
      bestArea = area;
      best = label;
    }
    label += 1;
  }

  const out = new Uint8Array(mask.length);
  if (best >= 0) {
    for (let i = 0; i < labels.length; i += 1) out[i] = labels[i] === best ? 1 : 0;
  }
  return { mask: out, area: bestArea };

  function visit(index: number): void {
    if (mask[index] === 1 && labels[index] === -1) {
      labels[index] = label;
      stack.push(index);
    }
  }
}

export function boundsOf(mask: Uint8Array, width: number, height: number): Box {
  let minX = width;
  let maxX = -1;
  let minY = height;
  let maxY = -1;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
  }
  if (maxX < 0) return { x: 0, y: 0, width: 0, height: 0 };
  return { x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1 };
}

/**
 * Locate the face and its landmarks.
 *
 * `raster` is downscaled internally; every coordinate in the result is in that
 * working space, and `width`/`height` say what it is.
 */
export function locateFace(source: Raster): FaceGeometry {
  const raster = downscale(source, WORKING_WIDTH);
  const { width, height } = raster;
  const gated = skinMaskAdaptive(raster);

  if (gated.coverage < MIN_SKIN_COVERAGE) return notFound(raster, gated.coverage);

  // Close with a radius proportional to the frame so eyes, brows and lips are
  // absorbed into the face blob instead of cutting it into pieces.
  const radius = Math.max(2, Math.round(Math.min(width, height) * 0.012));
  const closed = close(gated.mask, width, height, radius);
  const blob = largestBlob(closed, width, height);
  if (blob.area < minimumFaceArea(width, height)) return notFound(raster, gated.coverage);

  const skinOnly = new Uint8Array(blob.mask.length);
  for (let i = 0; i < skinOnly.length; i += 1) {
    skinOnly[i] = blob.mask[i] === 1 && gated.mask[i] === 1 ? 1 : 0;
  }

  const box = boundsOf(blob.mask, width, height);
  const moments = secondMoments(blob.mask, width);
  const landmarks = findLandmarks(raster, blob.mask, box);

  const interocular = distance(landmarks.leftEye, landmarks.rightEye);
  const roll =
    (Math.atan2(
      landmarks.rightEye.y - landmarks.leftEye.y,
      Math.max(1, landmarks.rightEye.x - landmarks.leftEye.x),
    ) *
      180) /
    Math.PI;

  // The nose tip sits on the line between the eye midpoint and the mouth, a
  // little above halfway — close enough for a region centre, and it does not
  // pretend to be a detected point.
  const eyeMid = midpoint(landmarks.leftEye, landmarks.rightEye);
  const noseTip = {
    x: eyeMid.x + (landmarks.mouth.x - eyeMid.x) * 0.62,
    y: eyeMid.y + (landmarks.mouth.y - eyeMid.y) * 0.62,
  };
  const chin = { x: landmarks.mouth.x, y: Math.min(height - 1, box.y + box.height * 0.98) };

  return {
    found: true,
    working: raster,
    width,
    height,
    mask: blob.mask,
    skinOnly,
    box,
    centre: moments.centre,
    semiMajor: moments.semiMajor,
    semiMinor: moments.semiMinor,
    roll,
    leftEye: landmarks.leftEye,
    rightEye: landmarks.rightEye,
    mouth: landmarks.mouth,
    noseTip,
    chin,
    interocular,
    estimated: landmarks.estimated,
    confidence: landmarks.confidence,
    skinCoverage: gated.coverage,
  };
}

function minimumFaceArea(width: number, height: number): number {
  return Math.round(width * height * 0.04);
}

function notFound(raster: Raster, coverage: number): FaceGeometry {
  const zero = { x: 0, y: 0 };
  const { width, height } = raster;
  return {
    found: false,
    working: raster,
    width,
    height,
    mask: new Uint8Array(width * height),
    skinOnly: new Uint8Array(width * height),
    box: { x: 0, y: 0, width: 0, height: 0 },
    centre: zero,
    semiMajor: 0,
    semiMinor: 0,
    roll: 0,
    leftEye: zero,
    rightEye: zero,
    mouth: zero,
    noseTip: zero,
    chin: zero,
    interocular: 0,
    estimated: true,
    confidence: 0,
    skinCoverage: coverage,
  };
}

interface Moments {
  readonly centre: Point;
  readonly semiMajor: number;
  readonly semiMinor: number;
  readonly orientation: number;
}

/** Centroid and principal axes of a blob, from its second central moments. */
export function secondMoments(mask: Uint8Array, width: number): Moments {
  let sumX = 0;
  let sumY = 0;
  let count = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    sumX += x;
    sumY += (i - x) / width;
    count += 1;
  }
  if (count === 0) {
    return { centre: { x: 0, y: 0 }, semiMajor: 0, semiMinor: 0, orientation: 0 };
  }

  const cx = sumX / count;
  const cy = sumY / count;
  let mxx = 0;
  let myy = 0;
  let mxy = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    mxx += (x - cx) ** 2;
    myy += (y - cy) ** 2;
    mxy += (x - cx) * (y - cy);
  }
  mxx /= count;
  myy /= count;
  mxy /= count;

  const common = Math.sqrt(Math.max(0, (mxx - myy) ** 2 + 4 * mxy * mxy));
  const major = (mxx + myy + common) / 2;
  const minor = (mxx + myy - common) / 2;

  return {
    centre: { x: cx, y: cy },
    // 2 sigma covers ~95% of the blob, which matches its visible extent.
    semiMajor: 2 * Math.sqrt(Math.max(0, major)),
    semiMinor: 2 * Math.sqrt(Math.max(0, minor)),
    orientation: 0.5 * Math.atan2(2 * mxy, mxx - myy),
  };
}

interface Landmarks {
  readonly leftEye: Point;
  readonly rightEye: Point;
  readonly mouth: Point;
  readonly estimated: boolean;
  readonly confidence: number;
}

/**
 * Eyes and mouth from row profiles.
 *
 * Both features are darker than the skin around them and both span a band of
 * rows, so a per-row "how dark and how not-skin is this row" profile has two
 * peaks in known places. The mouth peak is additionally red, which separates it
 * from a shadow under the jaw.
 *
 * Proportions used as search bands and as the fallback are Farkas'
 * anthropometric means: eyes near 0.42 of the face box from the top, mouth near
 * 0.75, interocular distance near 0.44 of face width.
 */
function findLandmarks(raster: Raster, faceMask: Uint8Array, box: Box): Landmarks {
  const { width, data } = raster;
  const grey = luma(raster);

  const skinLuma: number[] = [];
  for (let i = 0; i < faceMask.length; i += 1) {
    if (faceMask[i] === 1) skinLuma.push(grey[i] ?? 0);
  }
  const reference = mean(skinLuma);

  const rows = box.height;
  const darkness = new Float32Array(rows);
  const redness = new Float32Array(rows);

  for (let row = 0; row < rows; row += 1) {
    const y = box.y + row;
    let dark = 0;
    let red = 0;
    let count = 0;
    for (let x = box.x; x < box.x + box.width; x += 1) {
      const i = y * width + x;
      if (faceMask[i] !== 1) continue;
      const p = i * 4;
      const value = grey[i] ?? 0;
      dark += Math.max(0, reference - value);
      red += erythemaIndex({ r: data[p] ?? 0, g: data[p + 1] ?? 0, b: data[p + 2] ?? 0 });
      count += 1;
    }
    // Rows the mask barely covers are the very top and bottom of the head;
    // dividing by a tiny count there would manufacture a peak.
    const floor = Math.max(4, box.width * 0.2);
    darkness[row] = count < floor ? 0 : dark / count;
    redness[row] = count < floor ? 0 : red / count;
  }

  const smoothDark = smooth(darkness, Math.max(1, Math.round(rows * 0.02)));
  const smoothRed = smooth(redness, Math.max(1, Math.round(rows * 0.02)));

  const eyeRow = peakInBand(smoothDark, 0.22, 0.58);
  const mouthScore = new Float32Array(rows);
  for (let row = 0; row < rows; row += 1) {
    mouthScore[row] = (smoothDark[row] ?? 0) * 0.6 + (smoothRed[row] ?? 0) * 0.9;
  }
  const mouthRow = peakInBand(mouthScore, 0.62, 0.93);

  const eyes = eyeCentres(grey, faceMask, box, width, eyeRow.index, reference);
  const mouthX = darkestColumn(grey, faceMask, box, width, mouthRow.index, reference);

  const measured: Landmarks = {
    leftEye: eyes.left,
    rightEye: eyes.right,
    mouth: { x: mouthX, y: box.y + mouthRow.index },
    estimated: false,
    confidence: 0,
  };

  const plausible = checkPlausible(measured, box);
  if (plausible.ok) {
    // Confidence blends how peaked the two profiles were with how closely the
    // geometry matches a face. Both matter: a strong peak in the wrong place is
    // a hairline, and a face-shaped result from a flat profile is a coincidence.
    const sharpness = Math.min(1, (eyeRow.prominence + mouthRow.prominence) / 2 / 8);
    return { ...measured, confidence: 0.35 + 0.65 * Math.min(1, sharpness * plausible.score) };
  }
  return { ...proportional(box), estimated: true, confidence: 0.2 };
}

/** Farkas means, used when the profiles do not agree on a face. */
function proportional(box: Box): Landmarks {
  const eyeY = box.y + box.height * 0.42;
  const half = box.width * 0.22;
  const cx = box.x + box.width / 2;
  return {
    leftEye: { x: cx - half, y: eyeY },
    rightEye: { x: cx + half, y: eyeY },
    mouth: { x: cx, y: box.y + box.height * 0.75 },
    estimated: true,
    confidence: 0.2,
  };
}

function checkPlausible(landmarks: Landmarks, box: Box): { ok: boolean; score: number } {
  const interocular = distance(landmarks.leftEye, landmarks.rightEye);
  const ratio = box.width === 0 ? 0 : interocular / box.width;
  const eyeY = (landmarks.leftEye.y + landmarks.rightEye.y) / 2;
  const mouthBelow = landmarks.mouth.y - eyeY;
  const tilt = Math.abs(landmarks.rightEye.y - landmarks.leftEye.y) / Math.max(1, interocular);

  if (ratio < 0.25 || ratio > 0.62) return { ok: false, score: 0 };
  if (mouthBelow < box.height * 0.15) return { ok: false, score: 0 };
  if (tilt > 0.35) return { ok: false, score: 0 };

  // 1 at the anthropometric mean, falling off either side.
  const ratioScore = 1 - Math.min(1, Math.abs(ratio - 0.44) / 0.18);
  const tiltScore = 1 - Math.min(1, tilt / 0.35);
  return { ok: true, score: 0.5 + 0.5 * ratioScore * tiltScore };
}

function eyeCentres(
  grey: Float32Array,
  faceMask: Uint8Array,
  box: Box,
  width: number,
  eyeRow: number,
  reference: number,
): { left: Point; right: Point } {
  const bandHalf = Math.max(2, Math.round(box.height * 0.05));
  const y0 = Math.max(box.y, box.y + eyeRow - bandHalf);
  const y1 = Math.min(box.y + box.height - 1, box.y + eyeRow + bandHalf);
  const centreX = box.x + box.width / 2;

  // The nose bridge between the eyes is bright, so each half is searched
  // separately and the inner 12% is excluded to keep both centroids off it.
  const inner = box.width * 0.06;
  const left = darkCentroid(grey, faceMask, width, box.x, centreX - inner, y0, y1, reference);
  const right = darkCentroid(
    grey,
    faceMask,
    width,
    centreX + inner,
    box.x + box.width,
    y0,
    y1,
    reference,
  );

  return {
    left: left ?? { x: box.x + box.width * 0.28, y: box.y + eyeRow },
    right: right ?? { x: box.x + box.width * 0.72, y: box.y + eyeRow },
  };
}

function darkCentroid(
  grey: Float32Array,
  faceMask: Uint8Array,
  width: number,
  x0: number,
  x1: number,
  y0: number,
  y1: number,
  reference: number,
): Point | null {
  let sumX = 0;
  let sumY = 0;
  let weight = 0;
  for (let y = Math.round(y0); y <= Math.round(y1); y += 1) {
    for (let x = Math.round(x0); x < Math.round(x1); x += 1) {
      const i = y * width + x;
      if (faceMask[i] !== 1) continue;
      // Cubed so the darkest few pixels dominate; a linear weight drags the
      // centroid towards the middle of the search box.
      const w = Math.max(0, reference - (grey[i] ?? 0)) ** 3;
      sumX += x * w;
      sumY += y * w;
      weight += w;
    }
  }
  if (weight <= 0) return null;
  return { x: sumX / weight, y: sumY / weight };
}

function darkestColumn(
  grey: Float32Array,
  faceMask: Uint8Array,
  box: Box,
  width: number,
  mouthRow: number,
  reference: number,
): number {
  const bandHalf = Math.max(2, Math.round(box.height * 0.04));
  const point = darkCentroid(
    grey,
    faceMask,
    width,
    box.x + box.width * 0.2,
    box.x + box.width * 0.8,
    box.y + mouthRow - bandHalf,
    box.y + mouthRow + bandHalf,
    reference,
  );
  return point?.x ?? box.x + box.width / 2;
}

interface Peak {
  readonly index: number;
  /** How far the peak stands above the band's median, in the profile's units. */
  readonly prominence: number;
}

function peakInBand(profile: Float32Array, from: number, to: number): Peak {
  const start = Math.floor(profile.length * from);
  const end = Math.min(profile.length, Math.ceil(profile.length * to));
  let bestIndex = start;
  let best = -Infinity;
  const values: number[] = [];

  for (let i = start; i < end; i += 1) {
    const value = profile[i] ?? 0;
    values.push(value);
    if (value > best) {
      best = value;
      bestIndex = i;
    }
  }
  if (values.length === 0) return { index: Math.floor(profile.length / 2), prominence: 0 };

  const sorted = [...values].sort((a, b) => a - b);
  const median = sorted[Math.floor(sorted.length / 2)] ?? 0;
  return { index: bestIndex, prominence: Math.max(0, best - median) };
}

function smooth(profile: Float32Array, radius: number): Float32Array {
  const out = new Float32Array(profile.length);
  for (let i = 0; i < profile.length; i += 1) {
    let sum = 0;
    let count = 0;
    for (let d = -radius; d <= radius; d += 1) {
      const j = i + d;
      if (j < 0 || j >= profile.length) continue;
      sum += profile[j] ?? 0;
      count += 1;
    }
    out[i] = count === 0 ? 0 : sum / count;
  }
  return out;
}

export function distance(a: Point, b: Point): number {
  return Math.hypot(a.x - b.x, a.y - b.y);
}

export function midpoint(a: Point, b: Point): Point {
  return { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
}
