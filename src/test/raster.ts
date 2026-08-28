import { mulberry32 } from '../lib/prng';
import type { Raster } from '../analysis/pixels';

/** Test fixtures: synthetic frames with known ground truth. */

export interface Rgb {
  readonly r: number;
  readonly g: number;
  readonly b: number;
}

export function solid(width: number, height: number, colour: Rgb): Raster {
  const data = new Uint8ClampedArray(width * height * 4);
  for (let p = 0; p < data.length; p += 4) {
    data[p] = colour.r;
    data[p + 1] = colour.g;
    data[p + 2] = colour.b;
    data[p + 3] = 255;
  }
  return { width, height, data };
}

export function setPixel(raster: Raster, x: number, y: number, colour: Rgb): void {
  if (x < 0 || y < 0 || x >= raster.width || y >= raster.height) return;
  const p = (y * raster.width + x) * 4;
  raster.data[p] = colour.r;
  raster.data[p + 1] = colour.g;
  raster.data[p + 2] = colour.b;
  raster.data[p + 3] = 255;
}

export function fillDisc(
  raster: Raster,
  cx: number,
  cy: number,
  radius: number,
  colour: Rgb,
): void {
  for (let y = Math.floor(cy - radius); y <= Math.ceil(cy + radius); y += 1) {
    for (let x = Math.floor(cx - radius); x <= Math.ceil(cx + radius); x += 1) {
      if ((x - cx) ** 2 + (y - cy) ** 2 <= radius * radius) setPixel(raster, x, y, colour);
    }
  }
}

/**
 * A person-shaped silhouette on a plain background, with a known width at every
 * height. `profile` maps 0..1 down the body to a width in pixels.
 */
export function silhouette(options: {
  width: number;
  height: number;
  top: number;
  bottom: number;
  profile: (t: number) => number;
  background?: Rgb;
  subject?: Rgb;
}): Raster {
  const background = options.background ?? { r: 232, g: 232, b: 236 };
  const subject = options.subject ?? { r: 44, g: 44, b: 48 };
  const raster = solid(options.width, options.height, background);
  const bodyHeight = options.bottom - options.top;
  const centre = Math.floor(options.width / 2);

  for (let y = options.top; y < options.bottom; y += 1) {
    const t = (y - options.top) / bodyHeight;
    const halfWidth = options.profile(t) / 2;
    for (let x = Math.round(centre - halfWidth); x < Math.round(centre + halfWidth); x += 1) {
      setPixel(raster, x, y, subject);
    }
  }
  return raster;
}

/** Adds reproducible noise — used to make a frame measurably rougher or softer. */
export function addNoise(raster: Raster, amplitude: number, seed = 1): Raster {
  const random = mulberry32(seed);
  const data = new Uint8ClampedArray(raster.data);
  for (let p = 0; p < data.length; p += 4) {
    const jitter = (random() - 0.5) * 2 * amplitude;
    data[p] = (data[p] ?? 0) + jitter;
    data[p + 1] = (data[p + 1] ?? 0) + jitter;
    data[p + 2] = (data[p + 2] ?? 0) + jitter;
  }
  return { width: raster.width, height: raster.height, data };
}

/** Averages each pixel with its neighbours — a stand-in for motion blur. */
export function blurRaster(raster: Raster, passes = 1): Raster {
  let current = raster;
  for (let pass = 0; pass < passes; pass += 1) {
    const data = new Uint8ClampedArray(current.data);
    for (let y = 1; y < current.height - 1; y += 1) {
      for (let x = 1; x < current.width - 1; x += 1) {
        for (let channel = 0; channel < 3; channel += 1) {
          let sum = 0;
          for (let dy = -1; dy <= 1; dy += 1) {
            for (let dx = -1; dx <= 1; dx += 1) {
              sum += current.data[((y + dy) * current.width + (x + dx)) * 4 + channel] ?? 0;
            }
          }
          data[(y * current.width + x) * 4 + channel] = sum / 9;
        }
      }
    }
    current = { width: current.width, height: current.height, data };
  }
  return current;
}

export const SKIN: Rgb = { r: 224, g: 172, b: 140 };
export const LESION: Rgb = { r: 218, g: 138, b: 118 };
