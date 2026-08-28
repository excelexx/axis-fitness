/**
 * Body measurement from a single frame, on device, with no model involved.
 *
 * The method is deliberately plain: separate the subject from the background by
 * comparing each row against its own margins, take the width of the run through
 * the middle of the frame, and read that width at three heights. It is a
 * silhouette measurement — what it actually measures is how wide you are in the
 * picture, which is exactly what a ratio needs and is honest about what a phone
 * camera can know.
 *
 * Two consequences the product has to live with, and does:
 *
 *   - Absolute centimetres need a scale. There is no reference object in frame,
 *     so pixels become centimetres only after a one-off calibration (the user
 *     measures one thing with a tape). Without it the app reports ratios and
 *     relative change, and says so, rather than inventing a number.
 *   - It needs a background the subject stands out from. `found` is false when
 *     the separation is too weak to trust, and the capture screen says so
 *     instead of recording a confident wrong measurement.
 */

import { downscale, luma, median, type Raster } from './pixels';

/** Where on the body each metric is read, as a fraction of subject height. */
export const DEFAULT_BANDS = {
  shoulder: [0.14, 0.24],
  waist: [0.4, 0.5],
  calf: [0.78, 0.9],
} as const;

export type BandName = keyof typeof DEFAULT_BANDS;

export interface BodyFrameMeasurement {
  readonly found: boolean;
  /** Widths in pixels of the downscaled working image. */
  readonly widths: Readonly<Record<BandName, number>>;
  readonly subjectTop: number;
  readonly subjectBottom: number;
  readonly subjectHeight: number;
  /** Fraction of the frame the subject occupies — a sanity check on framing. */
  readonly coverage: number;
  /** Working resolution, so callers can reason about precision. */
  readonly workingWidth: number;
}

const WORKING_WIDTH = 320;
const MARGIN_FRACTION = 0.06;

export function measureBodyFrame(
  raster: Raster,
  bands: Readonly<Record<BandName, readonly [number, number]>> = DEFAULT_BANDS,
): BodyFrameMeasurement {
  const working = downscale(raster, WORKING_WIDTH);
  const { width, height } = working;
  const grey = luma(working);
  const margin = Math.max(2, Math.round(width * MARGIN_FRACTION));

  // Per-row widths of the subject run through the centre column.
  const rowWidths = new Array<number>(height).fill(0);
  let occupiedRows = 0;

  for (let y = 0; y < height; y += 1) {
    const background = rowBackground(grey, width, y, margin);
    const threshold = Math.max(10, background.spread * 2.5);
    const centre = Math.floor(width / 2);

    if (Math.abs((grey[y * width + centre] ?? 0) - background.level) <= threshold) {
      // Nothing distinguishable at the centre of this row.
      continue;
    }

    let left = centre;
    while (left > 0 && Math.abs((grey[y * width + left - 1] ?? 0) - background.level) > threshold) {
      left -= 1;
    }
    let right = centre;
    while (
      right < width - 1 &&
      Math.abs((grey[y * width + right + 1] ?? 0) - background.level) > threshold
    ) {
      right += 1;
    }

    const runWidth = right - left + 1;
    // A run spanning the whole row is a wall or a shadow, not a person.
    if (runWidth >= width - margin) continue;
    rowWidths[y] = runWidth;
    occupiedRows += 1;
  }

  const subjectTop = rowWidths.findIndex((value) => value > 0);
  const subjectBottom = findLastIndex(rowWidths, (value) => value > 0);
  const subjectHeight = subjectTop === -1 ? 0 : subjectBottom - subjectTop + 1;
  const coverage = height === 0 ? 0 : occupiedRows / height;

  // Below a third of the frame there is not enough of a person to measure.
  const found = subjectHeight > height * 0.35 && coverage > 0.3;

  const widths = {} as Record<BandName, number>;
  for (const name of Object.keys(bands) as BandName[]) {
    const band = bands[name];
    widths[name] = found ? bandWidth(rowWidths, subjectTop, subjectHeight, band) : 0;
  }

  return {
    found,
    widths,
    subjectTop: Math.max(0, subjectTop),
    subjectBottom: Math.max(0, subjectBottom),
    subjectHeight,
    coverage,
    workingWidth: width,
  };
}

/** Median of the row widths inside a band — robust to an arm crossing the edge. */
function bandWidth(
  rowWidths: readonly number[],
  top: number,
  subjectHeight: number,
  [from, to]: readonly [number, number],
): number {
  const start = Math.round(top + subjectHeight * from);
  const end = Math.round(top + subjectHeight * to);
  const slice = rowWidths.slice(start, Math.max(start + 1, end)).filter((value) => value > 0);
  return slice.length === 0 ? 0 : median(slice);
}

/** Level and spread of the background, taken from this row's own margins. */
function rowBackground(
  grey: Float32Array,
  width: number,
  y: number,
  margin: number,
): { level: number; spread: number } {
  const samples: number[] = [];
  for (let x = 0; x < margin; x += 1) {
    samples.push(grey[y * width + x] ?? 0, grey[y * width + (width - 1 - x)] ?? 0);
  }
  const level = median(samples);
  const spread = median(samples.map((value) => Math.abs(value - level)));
  return { level, spread };
}

function findLastIndex(values: readonly number[], predicate: (value: number) => boolean): number {
  for (let i = values.length - 1; i >= 0; i -= 1) {
    const value = values[i];
    if (value !== undefined && predicate(value)) return i;
  }
  return -1;
}

/**
 * Calibration turns pixel widths into centimetres. It is stored per module and
 * only valid while the camera stays the same distance away, which is what the
 * "mark a spot on the floor" step in the empty state is for.
 */
export interface Calibration {
  /** Pixels per centimetre at the working resolution. */
  readonly pixelsPerCm: number;
  readonly setAt: number;
}

export function calibrationFrom(measuredWidthPx: number, knownCm: number): Calibration | undefined {
  if (measuredWidthPx <= 0 || knownCm <= 0) return undefined;
  return { pixelsPerCm: measuredWidthPx / knownCm, setAt: Date.now() };
}

/**
 * A body circumference from a silhouette width. A limb is closer to an ellipse
 * than a circle, so the perimeter uses Ramanujan's approximation with a fixed
 * depth-to-width ratio per site — the same assumption every day, which is what
 * makes the *change* meaningful even though the absolute value is an estimate.
 */
const DEPTH_RATIO: Record<BandName, number> = {
  shoulder: 0.62,
  waist: 0.72,
  calf: 0.85,
};

export function circumferenceFromWidth(widthCm: number, band: BandName): number {
  if (widthCm <= 0) return 0;
  const a = widthCm / 2;
  const b = (widthCm * (DEPTH_RATIO[band] ?? 0.75)) / 2;
  const h = ((a - b) * (a - b)) / ((a + b) * (a + b));
  return Math.PI * (a + b) * (1 + (3 * h) / (10 + Math.sqrt(4 - 3 * h)));
}
