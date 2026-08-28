/**
 * Small, dependency-free image primitives. Everything here works on a plain
 * {width, height, data} raster rather than a DOM ImageData, so the measurement
 * code is pure, runs in a worker or a test, and never needs a browser.
 */

export interface Raster {
  readonly width: number;
  readonly height: number;
  /** RGBA, 4 bytes per pixel, row-major. */
  readonly data: Uint8ClampedArray;
}

export function rasterFrom(width: number, height: number, fill = 0): Raster {
  const data = new Uint8ClampedArray(width * height * 4);
  data.fill(fill);
  for (let i = 3; i < data.length; i += 4) data[i] = 255;
  return { width, height, data };
}

/** ITU-R BT.709 luma, 0..255. */
export function luma(raster: Raster): Float32Array {
  const { width, height, data } = raster;
  const out = new Float32Array(width * height);
  for (let i = 0, p = 0; i < out.length; i += 1, p += 4) {
    out[i] = 0.2126 * (data[p] ?? 0) + 0.7152 * (data[p + 1] ?? 0) + 0.0722 * (data[p + 2] ?? 0);
  }
  return out;
}

/**
 * Redness, as the excess of red over the other two channels, 0..255. Crude
 * compared with a proper a* channel, but stable under the white-balance shifts
 * a phone camera introduces between rooms, which matters more here.
 */
export function redness(raster: Raster): Float32Array {
  const { width, height, data } = raster;
  const out = new Float32Array(width * height);
  for (let i = 0, p = 0; i < out.length; i += 1, p += 4) {
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    out[i] = Math.max(0, r - (g + b) / 2);
  }
  return out;
}

/** Box-filter downscale. Averaging beats nearest-neighbour for measurement. */
export function downscale(raster: Raster, maxDimension: number): Raster {
  const { width, height } = raster;
  const scale = Math.min(1, maxDimension / Math.max(width, height));
  if (scale >= 1) return raster;

  const outWidth = Math.max(1, Math.round(width * scale));
  const outHeight = Math.max(1, Math.round(height * scale));
  const out = new Uint8ClampedArray(outWidth * outHeight * 4);
  const xRatio = width / outWidth;
  const yRatio = height / outHeight;

  for (let y = 0; y < outHeight; y += 1) {
    const y0 = Math.floor(y * yRatio);
    const y1 = Math.min(height, Math.max(y0 + 1, Math.floor((y + 1) * yRatio)));
    for (let x = 0; x < outWidth; x += 1) {
      const x0 = Math.floor(x * xRatio);
      const x1 = Math.min(width, Math.max(x0 + 1, Math.floor((x + 1) * xRatio)));
      let r = 0;
      let g = 0;
      let b = 0;
      let count = 0;
      for (let sy = y0; sy < y1; sy += 1) {
        for (let sx = x0; sx < x1; sx += 1) {
          const p = (sy * width + sx) * 4;
          r += raster.data[p] ?? 0;
          g += raster.data[p + 1] ?? 0;
          b += raster.data[p + 2] ?? 0;
          count += 1;
        }
      }
      const q = (y * outWidth + x) * 4;
      out[q] = r / count;
      out[q + 1] = g / count;
      out[q + 2] = b / count;
      out[q + 3] = 255;
    }
  }
  return { width: outWidth, height: outHeight, data: out };
}

/** 3x3 box blur — the low-pass half of the high-pass used for lesion finding. */
export function blur3(source: Float32Array, width: number, height: number): Float32Array {
  const out = new Float32Array(source.length);
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      let sum = 0;
      let count = 0;
      for (let dy = -1; dy <= 1; dy += 1) {
        const yy = y + dy;
        if (yy < 0 || yy >= height) continue;
        for (let dx = -1; dx <= 1; dx += 1) {
          const xx = x + dx;
          if (xx < 0 || xx >= width) continue;
          sum += source[yy * width + xx] ?? 0;
          count += 1;
        }
      }
      out[y * width + x] = sum / count;
    }
  }
  return out;
}

/** Variance of the Laplacian — the standard cheap focus measure. */
export function laplacianVariance(source: Float32Array, width: number, height: number): number {
  const values: number[] = [];
  for (let y = 1; y < height - 1; y += 1) {
    for (let x = 1; x < width - 1; x += 1) {
      const i = y * width + x;
      const value =
        4 * (source[i] ?? 0) -
        (source[i - 1] ?? 0) -
        (source[i + 1] ?? 0) -
        (source[i - width] ?? 0) -
        (source[i + width] ?? 0);
      values.push(value);
    }
  }
  return variance(values);
}

export function mean(values: ArrayLike<number>): number {
  if (values.length === 0) return 0;
  let sum = 0;
  for (let i = 0; i < values.length; i += 1) sum += values[i] ?? 0;
  return sum / values.length;
}

export function variance(values: ArrayLike<number>): number {
  if (values.length === 0) return 0;
  const m = mean(values);
  let sum = 0;
  for (let i = 0; i < values.length; i += 1) {
    const d = (values[i] ?? 0) - m;
    sum += d * d;
  }
  return sum / values.length;
}

export function standardDeviation(values: ArrayLike<number>): number {
  return Math.sqrt(variance(values));
}

export function median(values: readonly number[]): number {
  if (values.length === 0) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 0
    ? ((sorted[middle - 1] ?? 0) + (sorted[middle] ?? 0)) / 2
    : (sorted[middle] ?? 0);
}

export interface Component {
  readonly area: number;
  readonly minX: number;
  readonly maxX: number;
  readonly minY: number;
  readonly maxY: number;
}

/**
 * 4-connected labelling over a boolean mask, iterative so a large blob cannot
 * blow the stack. Used to turn a threshold map into countable lesions.
 */
export function connectedComponents(
  mask: Uint8Array,
  width: number,
  height: number,
  minArea = 1,
): Component[] {
  const seen = new Uint8Array(mask.length);
  const components: Component[] = [];
  const stack: number[] = [];

  for (let start = 0; start < mask.length; start += 1) {
    if (mask[start] !== 1 || seen[start] === 1) continue;
    seen[start] = 1;
    stack.length = 0;
    stack.push(start);

    let area = 0;
    let minX = width;
    let maxX = 0;
    let minY = height;
    let maxY = 0;

    while (stack.length > 0) {
      const index = stack.pop() ?? 0;
      const x = index % width;
      const y = (index - x) / width;
      area += 1;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;

      if (x > 0) push(index - 1);
      if (x < width - 1) push(index + 1);
      if (y > 0) push(index - width);
      if (y < height - 1) push(index + width);
    }

    if (area >= minArea) components.push({ area, minX, maxX, minY, maxY });
  }

  return components;

  function push(index: number): void {
    if (mask[index] === 1 && seen[index] === 0) {
      seen[index] = 1;
      stack.push(index);
    }
  }
}
