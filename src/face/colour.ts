/**
 * Colour science for skin.
 *
 * The existing body/skin measurement works in RGB and a crude red-excess
 * channel, which is enough to count blemishes but not enough to say anything
 * about tone, pigment or vascularity. Those need a perceptually uniform space
 * and the two optical-density indices dermatology photography actually uses:
 *
 *   ITA°            individual typology angle, from CIE L* and b*. The standard
 *                   way to place a skin tone on the very-light..dark scale from
 *                   a photograph, and the reason this app can adapt its
 *                   thresholds to the person rather than assuming pale skin.
 *   melanin index   log inverse reflectance in red — melanin absorbs broadly,
 *                   so the red channel's optical density tracks it.
 *   erythema index  green density minus a fixed share of red density, which
 *                   cancels melanin and leaves haemoglobin. This is what makes
 *                   redness measurable on deeply pigmented skin, where a plain
 *                   "red minus green" reads every face as inflamed.
 *
 * All of it is arithmetic on pixels. No calibration target means the absolute
 * values are indices rather than reflectance, and everything downstream treats
 * them that way.
 */

import type { Raster } from '../analysis/pixels';

export interface Rgb {
  readonly r: number;
  readonly g: number;
  readonly b: number;
}

export interface Lab {
  readonly l: number;
  readonly a: number;
  readonly b: number;
}

/** sRGB 0..255 to linear-light 0..1, with the real piecewise transfer curve. */
export function srgbToLinear(channel: number): number {
  const c = Math.min(1, Math.max(0, channel / 255));
  return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
}

export function linearToSrgb(linear: number): number {
  const c = Math.min(1, Math.max(0, linear));
  const encoded = c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055;
  return encoded * 255;
}

/** D65 white point, the sRGB reference. */
const WHITE_X = 0.95047;
const WHITE_Y = 1.0;
const WHITE_Z = 1.08883;

export function rgbToLab(rgb: Rgb): Lab {
  const r = srgbToLinear(rgb.r);
  const g = srgbToLinear(rgb.g);
  const b = srgbToLinear(rgb.b);

  const x = (0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / WHITE_X;
  const y = (0.2126729 * r + 0.7151522 * g + 0.072175 * b) / WHITE_Y;
  const z = (0.0193339 * r + 0.119192 * g + 0.9503041 * b) / WHITE_Z;

  const fx = labF(x);
  const fy = labF(y);
  const fz = labF(z);

  return { l: 116 * fy - 16, a: 500 * (fx - fy), b: 200 * (fy - fz) };
}

const EPSILON = 216 / 24389;
const KAPPA = 24389 / 27;

function labF(t: number): number {
  return t > EPSILON ? Math.cbrt(t) : (KAPPA * t + 16) / 116;
}

/** CIE76 difference. Coarse next to CIEDE2000, and adequate for a trend. */
export function deltaE(a: Lab, b: Lab): number {
  return Math.sqrt((a.l - b.l) ** 2 + (a.a - b.a) ** 2 + (a.b - b.b) ** 2);
}

/**
 * Individual typology angle, in degrees. Higher is lighter: above 55° is very
 * light, below −30° is dark. Chardon's classification, used here to pick
 * tone-appropriate thresholds rather than to label the person.
 */
export function individualTypologyAngle(lab: Lab): number {
  if (lab.b === 0) return lab.l >= 50 ? 90 : -90;
  return (Math.atan((lab.l - 50) / lab.b) * 180) / Math.PI;
}

export type ToneClass = 'very light' | 'light' | 'intermediate' | 'tan' | 'brown' | 'dark';

export function toneClassOf(ita: number): ToneClass {
  if (ita > 55) return 'very light';
  if (ita > 41) return 'light';
  if (ita > 28) return 'intermediate';
  if (ita > 10) return 'tan';
  if (ita > -30) return 'brown';
  return 'dark';
}

/**
 * Where a tone sits on 0..1 from darkest to lightest. Thresholds that scale
 * with pigment — contrast-based ones, mostly — multiply through this instead of
 * being tuned on one complexion.
 */
export function tonePosition(ita: number): number {
  return clamp01((ita + 50) / 120);
}

/**
 * Melanin index: optical density of the red channel. Red light is absorbed by
 * melanin and largely ignored by haemoglobin, so this separates the two.
 */
export function melaninIndex(rgb: Rgb): number {
  return 100 * Math.log10(1 / reflectance(rgb.r));
}

/**
 * Erythema index (Dawson). The 1.335 coefficient is what cancels the melanin
 * contribution carried in the green channel, which is the whole point: without
 * it, redness and pigment are hopelessly confounded.
 */
export function erythemaIndex(rgb: Rgb): number {
  return 100 * (Math.log10(1 / reflectance(rgb.g)) - 1.335 * Math.log10(1 / reflectance(rgb.r)));
}

/** Guards the log: a pixel at zero is a clipped shadow, not infinite density. */
function reflectance(channel: number): number {
  return Math.min(1, Math.max(0.004, channel / 255));
}

/**
 * Grey-world illuminant estimate and correction.
 *
 * The protocol is same room, same light, every day, and the whole app leans on
 * that. It still drifts — a cloudy morning, a different bulb — and an
 * uncorrected drift shows up as a change in every colour metric at once. Scaling
 * each channel so the frame's own mean is neutral removes most of it. It is the
 * wrong correction for a frame that is genuinely mostly one colour, so it is
 * applied over the skin mask only, where the assumption is defensible.
 */
export function greyWorldGains(raster: Raster, mask?: Uint8Array): Rgb {
  const { data } = raster;
  let r = 0;
  let g = 0;
  let b = 0;
  let count = 0;
  for (let i = 0, p = 0; p < data.length; i += 1, p += 4) {
    if (mask && mask[i] !== 1) continue;
    r += data[p] ?? 0;
    g += data[p + 1] ?? 0;
    b += data[p + 2] ?? 0;
    count += 1;
  }
  if (count === 0) return { r: 1, g: 1, b: 1 };

  const meanR = r / count;
  const meanG = g / count;
  const meanB = b / count;
  const grey = (meanR + meanG + meanB) / 3;
  if (grey <= 0) return { r: 1, g: 1, b: 1 };

  // Gains are clamped: a hard cast is a lighting problem the capture screen
  // should report, not something to silently divide away.
  return {
    r: clamp(grey / Math.max(1, meanR), 0.75, 1.35),
    g: clamp(grey / Math.max(1, meanG), 0.75, 1.35),
    b: clamp(grey / Math.max(1, meanB), 0.75, 1.35),
  };
}

export function applyGains(raster: Raster, gains: Rgb): Raster {
  const data = new Uint8ClampedArray(raster.data);
  for (let p = 0; p < data.length; p += 4) {
    data[p] = (data[p] ?? 0) * gains.r;
    data[p + 1] = (data[p + 1] ?? 0) * gains.g;
    data[p + 2] = (data[p + 2] ?? 0) * gains.b;
  }
  return { width: raster.width, height: raster.height, data };
}

/** How far the illuminant is from neutral, 0..1. Above ~0.25 is a visible cast. */
export function colourCastStrength(gains: Rgb): number {
  const spread = Math.max(gains.r, gains.g, gains.b) - Math.min(gains.r, gains.g, gains.b);
  return clamp01(spread / 0.6);
}

/**
 * Centre of the skin locus in normalised rgb, and how far off it counts as a
 * cast.
 *
 * Skin chromaticity is remarkably consistent across every tone — it is why a
 * fixed chrominance gate finds faces at all. Melanin changes how much light
 * comes back, not much its ratio. So a face sitting off this band is evidence
 * about the light, not about the person, which is exactly what the cast
 * measure is supposed to capture.
 */
const SKIN_LOCUS_R = 0.415;
const SKIN_LOCUS_G = 0.327;
const CAST_SCALE = 0.055;

/**
 * How far the measured skin sits from the skin locus, 0..1.
 *
 * This replaces a grey-world estimate, which reports a heavy cast on every
 * correctly exposed photograph of a face for the simple reason that skin is not
 * grey.
 */
export function skinCastDeviation(mean: Rgb): number {
  const total = mean.r + mean.g + mean.b;
  if (total <= 0) return 0;
  const r = mean.r / total;
  const g = mean.g / total;
  return clamp01(Math.hypot(r - SKIN_LOCUS_R, g - SKIN_LOCUS_G) / CAST_SCALE);
}

export interface ColourStats {
  readonly pixels: number;
  readonly mean: Rgb;
  readonly lab: Lab;
  readonly ita: number;
  readonly tone: ToneClass;
  readonly melanin: number;
  readonly erythema: number;
  /** Spread of L* across the region — the raw material of "evenness". */
  readonly lightnessSpread: number;
  /** Spread of the erythema index — patchy redness rather than a flush. */
  readonly erythemaSpread: number;
}

export const EMPTY_COLOUR_STATS: ColourStats = {
  pixels: 0,
  mean: { r: 0, g: 0, b: 0 },
  lab: { l: 0, a: 0, b: 0 },
  ita: 0,
  tone: 'intermediate',
  melanin: 0,
  erythema: 0,
  lightnessSpread: 0,
  erythemaSpread: 0,
};

/**
 * Colour summary over a mask. Means are taken in linear light and converted
 * once, because averaging gamma-encoded values biases every result towards the
 * lighter pixels.
 */
export function colourStats(raster: Raster, mask: Uint8Array): ColourStats {
  const { data } = raster;
  let linearR = 0;
  let linearG = 0;
  let linearB = 0;
  let count = 0;

  const lightness: number[] = [];
  const erythema: number[] = [];

  for (let i = 0, p = 0; i < mask.length; i += 1, p += 4) {
    if (mask[i] !== 1) continue;
    const rgb = { r: data[p] ?? 0, g: data[p + 1] ?? 0, b: data[p + 2] ?? 0 };
    linearR += srgbToLinear(rgb.r);
    linearG += srgbToLinear(rgb.g);
    linearB += srgbToLinear(rgb.b);
    count += 1;
    lightness.push(rgbToLab(rgb).l);
    erythema.push(erythemaIndex(rgb));
  }

  if (count === 0) return EMPTY_COLOUR_STATS;

  const mean: Rgb = {
    r: linearToSrgb(linearR / count),
    g: linearToSrgb(linearG / count),
    b: linearToSrgb(linearB / count),
  };
  const lab = rgbToLab(mean);
  const ita = individualTypologyAngle(lab);

  return {
    pixels: count,
    mean,
    lab,
    ita,
    tone: toneClassOf(ita),
    melanin: melaninIndex(mean),
    erythema: erythemaIndex(mean),
    lightnessSpread: standardDeviationOf(lightness),
    erythemaSpread: standardDeviationOf(erythema),
  };
}

function standardDeviationOf(values: readonly number[]): number {
  if (values.length === 0) return 0;
  let sum = 0;
  for (const value of values) sum += value;
  const mean = sum / values.length;
  let acc = 0;
  for (const value of values) acc += (value - mean) ** 2;
  return Math.sqrt(acc / values.length);
}

export function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

export function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}
