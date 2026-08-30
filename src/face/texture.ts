/**
 * Texture operators: the four things skin does to light that the colour
 * channels cannot see.
 *
 *   shine    sebum is a smooth film, so it reflects specularly. A specular
 *            highlight is bright *and* desaturated, because it reflects the
 *            illuminant rather than the skin — which is what separates oil from
 *            a pale patch of skin, and why "bright pixels" alone is useless.
 *   lines    a wrinkle is a dark valley with one long axis. That is exactly the
 *            structure a Hessian ridge filter is built to find, and the
 *            eigenvector gives the direction, so horizontal forehead lines can
 *            be told apart from radiating crow's feet.
 *   pores    small, round, dark, all one size. A Laplacian-of-Gaussian at the
 *            pore scale responds to those and ignores both fine noise and the
 *            broad shading a cheek carries.
 *   flaking  dry skin lifts into small bright scales — high-frequency, positive
 *            excursions in luma with almost no colour of their own.
 *
 * Everything here is scale-aware: the caller passes sigma in pixels, derived
 * from the interocular distance, so a phone held closer does not read as
 * coarser skin.
 */

import { mean, type Raster } from '../analysis/pixels';

/**
 * Floor on the Frangi contrast constant. See `ridgeFilter` — without it the
 * measure is relative and every surface looks equally textured.
 */
export const MINIMUM_STRUCTURE = 2.5;

/** Separable Gaussian blur. Radius is 3 sigma, where the kernel is ~0.4% of peak. */
export function gaussianBlur(
  source: Float32Array,
  width: number,
  height: number,
  sigma: number,
): Float32Array {
  if (sigma <= 0) return Float32Array.from(source);
  const radius = Math.max(1, Math.ceil(sigma * 3));
  const kernel = new Float32Array(radius * 2 + 1);
  let sum = 0;
  for (let i = -radius; i <= radius; i += 1) {
    const value = Math.exp(-(i * i) / (2 * sigma * sigma));
    kernel[i + radius] = value;
    sum += value;
  }
  for (let i = 0; i < kernel.length; i += 1) kernel[i] = (kernel[i] ?? 0) / sum;

  const horizontal = new Float32Array(source.length);
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      let acc = 0;
      for (let k = -radius; k <= radius; k += 1) {
        const sx = clampInt(x + k, 0, width - 1);
        acc += (source[y * width + sx] ?? 0) * (kernel[k + radius] ?? 0);
      }
      horizontal[y * width + x] = acc;
    }
  }

  const out = new Float32Array(source.length);
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      let acc = 0;
      for (let k = -radius; k <= radius; k += 1) {
        const sy = clampInt(y + k, 0, height - 1);
        acc += (horizontal[sy * width + x] ?? 0) * (kernel[k + radius] ?? 0);
      }
      out[y * width + x] = acc;
    }
  }
  return out;
}

/** Difference of Gaussians — a band-pass, used to isolate one texture scale. */
export function bandPass(
  source: Float32Array,
  width: number,
  height: number,
  sigma: number,
  ratio = 1.6,
): Float32Array {
  const inner = gaussianBlur(source, width, height, sigma);
  const outer = gaussianBlur(source, width, height, sigma * ratio);
  const out = new Float32Array(source.length);
  for (let i = 0; i < out.length; i += 1) out[i] = (inner[i] ?? 0) - (outer[i] ?? 0);
  return out;
}

export interface RidgeField {
  /** 0..1 ridge strength — how much this pixel looks like a dark line. */
  readonly strength: Float32Array;
  /** Direction the line runs, radians, 0 = horizontal, wrapping at pi. */
  readonly orientation: Float32Array;
}

/**
 * Hessian ridge filter (the Frangi vesselness measure, in 2D).
 *
 * A wrinkle is a valley: bright skin, dark crease, bright skin. In the Hessian
 * that shows as one large positive eigenvalue across the crease and a small one
 * along it. Frangi's ratio of the two rejects blobs — a spot has two large
 * eigenvalues — which is what keeps this from counting every blemish as a line.
 *
 * The response is scale-normalised by sigma squared so responses at different
 * scales can be compared and taken as a maximum.
 */
export function ridgeFilter(
  grey: Float32Array,
  width: number,
  height: number,
  sigma: number,
): RidgeField {
  const smoothed = gaussianBlur(grey, width, height, sigma);
  const strength = new Float32Array(grey.length);
  const orientation = new Float32Array(grey.length);
  const norm = sigma * sigma;

  // Beta controls blob rejection; c is set from the image's own structure below.
  const beta = 0.5;
  const structure = new Float32Array(grey.length);
  const lambdaBig = new Float32Array(grey.length);
  const ratio = new Float32Array(grey.length);

  for (let y = 1; y < height - 1; y += 1) {
    for (let x = 1; x < width - 1; x += 1) {
      const i = y * width + x;
      const centre = smoothed[i] ?? 0;
      const lxx = norm * ((smoothed[i - 1] ?? 0) - 2 * centre + (smoothed[i + 1] ?? 0));
      const lyy = norm * ((smoothed[i - width] ?? 0) - 2 * centre + (smoothed[i + width] ?? 0));
      const lxy =
        (norm *
          ((smoothed[i - width - 1] ?? 0) +
            (smoothed[i + width + 1] ?? 0) -
            (smoothed[i - width + 1] ?? 0) -
            (smoothed[i + width - 1] ?? 0))) /
        4;

      const half = (lxx + lyy) / 2;
      const spread = Math.sqrt(Math.max(0, ((lxx - lyy) / 2) ** 2 + lxy * lxy));
      const first = half + spread;
      const second = half - spread;

      // Order by magnitude: big is across the line, small is along it.
      const big = Math.abs(first) >= Math.abs(second) ? first : second;
      const small = Math.abs(first) >= Math.abs(second) ? second : first;

      // A dark line has a positive principal curvature. A bright ridge — the
      // highlight on the bridge of the nose — has a negative one and is dropped.
      if (big <= 0) continue;

      lambdaBig[i] = big;
      ratio[i] = Math.abs(small) / Math.abs(big);
      structure[i] = Math.sqrt(first * first + second * second);

      // Across-line direction, then rotate a quarter turn to get along-line.
      const across = 0.5 * Math.atan2(2 * lxy, lxx - lyy);
      orientation[i] = wrapAngle(across + Math.PI / 2);
    }
  }

  /*
   * c is half the maximum structureness, as Frangi suggests — but with a floor.
   *
   * The adaptive form alone is what makes a purely relative detector: on a
   * perfectly smooth surface it normalises the largest speck of noise up to a
   * strength near one, so every face measures as lined. The floor is in the
   * units of the scale-normalised Hessian and corresponds to about two luma
   * units of curvature across the crease, which is roughly the shallowest
   * structure a phone camera resolves at all.
   */
  let maxStructure = 0;
  for (let i = 0; i < structure.length; i += 1) {
    const value = structure[i] ?? 0;
    if (value > maxStructure) maxStructure = value;
  }
  const c = Math.max(MINIMUM_STRUCTURE, maxStructure / 2);

  for (let i = 0; i < strength.length; i += 1) {
    if ((lambdaBig[i] ?? 0) <= 0) continue;
    const rb = ratio[i] ?? 0;
    const s = structure[i] ?? 0;
    strength[i] = Math.exp(-(rb * rb) / (2 * beta * beta)) * (1 - Math.exp(-(s * s) / (2 * c * c)));
  }

  return { strength, orientation };
}

/** Strongest ridge response across several scales — wrinkles are not all one width. */
export function multiScaleRidges(
  grey: Float32Array,
  width: number,
  height: number,
  sigmas: readonly number[],
): RidgeField {
  const strength = new Float32Array(grey.length);
  const orientation = new Float32Array(grey.length);
  for (const sigma of sigmas) {
    const field = ridgeFilter(grey, width, height, sigma);
    for (let i = 0; i < strength.length; i += 1) {
      const value = field.strength[i] ?? 0;
      if (value > (strength[i] ?? 0)) {
        strength[i] = value;
        orientation[i] = field.orientation[i] ?? 0;
      }
    }
  }
  return { strength, orientation };
}

export interface LineMeasure {
  /** Mean ridge strength over the region, 0..1. */
  readonly density: number;
  /** Share of ridge energy running within tolerance of the expected direction. */
  readonly alignment: number;
  /** Longest connected run of ridge pixels, in interocular units. */
  readonly longest: number;
}

/**
 * How lined a region is, and whether the lines run the way that region's lines
 * run. Forehead lines are horizontal; crow's feet radiate from the eye corner;
 * a nasolabial fold runs diagonally. Scoring alignment as well as density is
 * what stops a stray shadow or a strand of hair from reading as a wrinkle.
 */
export function measureLines(
  field: RidgeField,
  mask: Uint8Array,
  width: number,
  expectedAngle: number,
  tolerance: number,
  unit: number,
): LineMeasure {
  let total = 0;
  let aligned = 0;
  let count = 0;

  const strong = new Uint8Array(mask.length);
  const values: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    values.push(field.strength[i] ?? 0);
  }
  if (values.length === 0) return { density: 0, alignment: 0, longest: 0 };

  const threshold = Math.max(0.06, percentile(values, 0.9));

  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const strength = field.strength[i] ?? 0;
    total += strength;
    count += 1;
    if (strength >= threshold) {
      strong[i] = 1;
      const delta = angleDifference(field.orientation[i] ?? 0, expectedAngle);
      if (delta <= tolerance) aligned += strength;
    }
  }

  let strongEnergy = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (strong[i] === 1) strongEnergy += field.strength[i] ?? 0;
  }

  return {
    density: count === 0 ? 0 : total / count,
    alignment: strongEnergy === 0 ? 0 : aligned / strongEnergy,
    longest: longestRun(strong, mask.length, width) / Math.max(1, unit),
  };
}

/** Longest 8-connected chain in a thresholded ridge map, in pixels. */
function longestRun(strong: Uint8Array, length: number, width: number): number {
  const seen = new Uint8Array(length);
  const stack: number[] = [];
  let best = 0;

  for (let start = 0; start < length; start += 1) {
    if (strong[start] !== 1 || seen[start] === 1) continue;
    seen[start] = 1;
    stack.length = 0;
    stack.push(start);
    let minX = width;
    let maxX = 0;
    let minY = Infinity;
    let maxY = 0;

    while (stack.length > 0) {
      const index = stack.pop() ?? 0;
      const x = index % width;
      const y = (index - x) / width;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;

      for (let dy = -1; dy <= 1; dy += 1) {
        for (let dx = -1; dx <= 1; dx += 1) {
          if (dx === 0 && dy === 0) continue;
          const nx = x + dx;
          const ny = y + dy;
          if (nx < 0 || nx >= width) continue;
          const neighbour = ny * width + nx;
          if (neighbour < 0 || neighbour >= length) continue;
          if (strong[neighbour] === 1 && seen[neighbour] === 0) {
            seen[neighbour] = 1;
            stack.push(neighbour);
          }
        }
      }
    }
    // Diagonal extent, not pixel count: a blob of forty pixels is not a line.
    const extent = Math.hypot(maxX - minX, maxY - minY);
    if (extent > best) best = extent;
  }
  return best;
}

export interface SpecularMeasure {
  /** Share of the region carrying a specular highlight, 0..1. */
  readonly coverage: number;
  /** Mean excess brightness of those highlights over the region's own skin. */
  readonly intensity: number;
  /** How clumped the highlights are — oil sheets, a flash reflection is a dot. */
  readonly spread: number;
}

/**
 * Specular highlights, by the minimum-channel method.
 *
 * min(R,G,B) is the part of a pixel every channel shares. Diffuse skin has a
 * low minimum because it absorbs blue and green; a specular reflection carries
 * the illuminant's own colour, so its minimum lifts. Thresholding the minimum
 * channel against the region's own distribution therefore finds oil without
 * finding pale skin, which a luma threshold cannot do.
 */
export function measureSpecular(
  raster: Raster,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): SpecularMeasure {
  const { data } = raster;

  /*
   * Smooth the minimum-channel image before thresholding.
   *
   * Sebum is a film: it covers a patch of skin, so its signature is a raised
   * minimum channel over an area. Skin grain raises the minimum channel too,
   * one pixel at a time, and on an unsmoothed image the two are
   * indistinguishable — a matte but textured face reads as oily, which is the
   * single most consequential thing this measurement could get wrong. Blurring
   * at a fraction of the interocular distance averages the grain away and
   * leaves the film.
   */
  const raw = new Float32Array(mask.length);
  for (let i = 0, p = 0; i < mask.length; i += 1, p += 4) {
    raw[i] = Math.min(data[p] ?? 0, data[p + 1] ?? 0, data[p + 2] ?? 0);
  }
  const smoothed = gaussianBlur(raw, width, height, Math.max(1, unit / 30));

  const minimums: number[] = [];
  const lumas: number[] = [];
  const indices: number[] = [];

  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const p = i * 4;
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    minimums.push(smoothed[i] ?? 0);
    lumas.push(0.2126 * r + 0.7152 * g + 0.0722 * b);
    indices.push(i);
  }
  if (minimums.length < 16) return { coverage: 0, intensity: 0, spread: 0 };

  const base = percentile(minimums, 0.5);
  const upper = percentile(minimums, 0.95);
  // A face with no shine has a narrow minimum-channel distribution, so the gap
  // between median and 95th is small and the threshold lands above everything.
  const threshold = base + Math.max(6, (upper - base) * 0.55);
  const meanLuma = mean(lumas);

  const highlight = new Uint8Array(mask.length);
  let count = 0;
  let excess = 0;
  for (let k = 0; k < minimums.length; k += 1) {
    if ((minimums[k] ?? 0) < threshold) continue;
    const i = indices[k] ?? 0;
    highlight[i] = 1;
    count += 1;
    excess += Math.max(0, (lumas[k] ?? 0) - meanLuma);
  }

  if (count === 0) return { coverage: 0, intensity: 0, spread: 0 };

  return {
    coverage: count / minimums.length,
    intensity: excess / count,
    spread: clumpiness(highlight, mask, width),
  };
}

/**
 * How much of the highlight sits in one patch rather than scattered.
 *
 * Sebum covers a zone; a ring light leaves a small bright disc. Both raise
 * coverage, and only the second is concentrated, so this is what keeps a lamp
 * reflection from being reported as an oily T-zone.
 */
function clumpiness(highlight: Uint8Array, mask: Uint8Array, width: number): number {
  let sumX = 0;
  let sumY = 0;
  let count = 0;
  for (let i = 0; i < highlight.length; i += 1) {
    if (highlight[i] !== 1) continue;
    const x = i % width;
    sumX += x;
    sumY += (i - x) / width;
    count += 1;
  }
  if (count === 0) return 0;
  const cx = sumX / count;
  const cy = sumY / count;

  let spread = 0;
  for (let i = 0; i < highlight.length; i += 1) {
    if (highlight[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    spread += Math.hypot(x - cx, y - cy);
  }
  const meanRadius = spread / count;

  // Compare with the radius of the region itself: a highlight spread as widely
  // as the region is diffuse, one much tighter is a point source.
  let regionCount = 0;
  let regionSumX = 0;
  let regionSumY = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    regionSumX += x;
    regionSumY += (i - x) / width;
    regionCount += 1;
  }
  if (regionCount === 0) return 0;
  const rx = regionSumX / regionCount;
  const ry = regionSumY / regionCount;
  let regionSpread = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    regionSpread += Math.hypot(x - rx, y - ry);
  }
  const regionRadius = regionSpread / regionCount;
  if (regionRadius <= 0) return 0;
  return Math.min(1, meanRadius / regionRadius);
}

/** Minimum band-pass contrast, in luma units, for a pore to be counted. */
export const PORE_FLOOR = 1.6;

export interface PoreMeasure {
  /** Pores per square interocular unit. */
  readonly density: number;
  /** Mean pore area, in square pixels at working resolution. */
  readonly size: number;
  /** Share of region area taken up by pores, 0..1. */
  readonly coverage: number;
}

/**
 * Pores, as small dark round spots at a known scale.
 *
 * The band-pass is centred on the pore scale — roughly a fiftieth of the
 * interocular distance — and the size gate throws away anything too large to be
 * a pore, which is how this stays separate from the blemish count the original
 * skin measurement already produces.
 */
export function measurePores(
  grey: Float32Array,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): PoreMeasure {
  const sigma = Math.max(0.7, unit / 55);
  const response = bandPass(grey, width, height, sigma, 2.2);

  const values: number[] = [];
  const magnitudes: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    values.push(-(response[i] ?? 0));
    magnitudes.push(Math.abs(response[i] ?? 0));
  }
  if (values.length < 32) return { density: 0, size: 0, coverage: 0 };

  // A percentile alone always fires: it selects the top 3.5% of whatever is
  // there, noise included. Requiring the response to clear four times the
  // region's own noise floor — the median absolute response — is what makes a
  // smooth surface return nothing instead of returning its own grain.
  const noise = percentile(magnitudes, 0.5);
  const threshold = Math.max(percentile(values, 0.965), PORE_FLOOR, noise * 5);

  const spots = new Uint8Array(mask.length);
  for (let i = 0; i < mask.length; i += 1) {
    spots[i] = mask[i] === 1 && -(response[i] ?? 0) >= threshold ? 1 : 0;
  }

  const maxArea = Math.max(4, Math.round(Math.PI * (unit / 18) ** 2));
  // Three pixels, not two: a two-pixel blob is a pair of adjacent noise peaks
  // at any realistic grain, and counting those is how a matte cheek acquires a
  // hundred pores.
  const minArea = 3;
  // Pores are round. 2.2 leaves room for a pore sitting on a slight fold.
  const blobs = labelBlobs(spots, width, height, minArea, maxArea, 2.2);
  if (blobs.length === 0) return { density: 0, size: 0, coverage: 0 };

  let area = 0;
  for (const blob of blobs) area += blob.area;
  let regionArea = 0;
  for (let i = 0; i < mask.length; i += 1) regionArea += mask[i] === 1 ? 1 : 0;

  const unitArea = Math.max(1, unit * unit);
  return {
    density: (blobs.length / Math.max(1, regionArea)) * unitArea,
    // Reported inside the size gate's own range, so the number means "how large
    // for a pore" rather than "how many pixels at whatever resolution".
    size: clamp01((area / blobs.length - minArea) / Math.max(1, maxArea - minArea)),
    coverage: regionArea === 0 ? 0 : area / regionArea,
  };
}

/**
 * Flaking: small bright scales with no colour of their own.
 *
 * Dry skin lifts at the edges and catches light, which reads as a positive
 * high-frequency excursion in luma. Requiring the excursion to be achromatic is
 * what separates a scale from a raised, inflamed papule, which is bright *and*
 * red.
 */
export function measureFlaking(
  raster: Raster,
  grey: Float32Array,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): number {
  // Same scale argument as `highFrequencyEnergy`: a scale is a few pixels of
  // relief, and a coarser band measures the shape of the face instead.
  const sigma = Math.max(0.8, unit / 70);
  const detail = bandPass(grey, width, height, sigma, 2.0);
  const { data } = raster;

  const positives: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    positives.push(Math.max(0, detail[i] ?? 0));
  }
  if (positives.length < 32) return 0;

  const threshold = Math.max(1.5, percentile(positives, 0.94));
  let scales = 0;
  let region = 0;

  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    region += 1;
    if ((detail[i] ?? 0) < threshold) continue;
    const p = i * 4;
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    const maxChannel = Math.max(r, g, b);
    const saturation = maxChannel === 0 ? 0 : (maxChannel - Math.min(r, g, b)) / maxChannel;
    // Skin sits around 0.25-0.4 saturation; a scale reflects white and drops well below it.
    if (saturation < 0.26) scales += 1;
  }

  return region === 0 ? 0 : scales / region;
}

export interface Blob {
  readonly area: number;
  readonly width: number;
  readonly height: number;
  /** Longer side over shorter side. A spot is near 1; a crease is not. */
  readonly elongation: number;
}

/**
 * 8-connected blobs within an area gate.
 *
 * The elongation is what makes this usable for counting spots: thresholding a
 * band-pass over a lined face produces plenty of blobs inside any sensible area
 * range, and they are all long and thin. Counting them as marks is how a
 * wrinkle turns into a report of hyperpigmentation.
 */
export function labelBlobs(
  mask: Uint8Array,
  width: number,
  height: number,
  minArea: number,
  maxArea: number,
  maxElongation = Infinity,
): Blob[] {
  const seen = new Uint8Array(mask.length);
  const stack: number[] = [];
  const blobs: Blob[] = [];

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
      area += 1;
      const x = index % width;
      const y = (index - x) / width;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      for (let dy = -1; dy <= 1; dy += 1) {
        const ny = y + dy;
        if (ny < 0 || ny >= height) continue;
        for (let dx = -1; dx <= 1; dx += 1) {
          const nx = x + dx;
          if (nx < 0 || nx >= width) continue;
          const neighbour = ny * width + nx;
          if (mask[neighbour] === 1 && seen[neighbour] === 0) {
            seen[neighbour] = 1;
            stack.push(neighbour);
          }
        }
      }
    }
    if (area < minArea || area > maxArea) continue;
    const blobWidth = maxX - minX + 1;
    const blobHeight = maxY - minY + 1;
    const elongation =
      Math.max(blobWidth, blobHeight) / Math.max(1, Math.min(blobWidth, blobHeight));
    if (elongation > maxElongation) continue;
    blobs.push({ area, width: blobWidth, height: blobHeight, elongation });
  }
  return blobs;
}

export function percentile(values: readonly number[], fraction: number): number {
  if (values.length === 0) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  const index = Math.min(
    sorted.length - 1,
    Math.max(0, Math.round(fraction * (sorted.length - 1))),
  );
  return sorted[index] ?? 0;
}

/** Smallest angle between two undirected orientations, in radians. */
export function angleDifference(a: number, b: number): number {
  let delta = Math.abs(wrapAngle(a) - wrapAngle(b));
  if (delta > Math.PI / 2) delta = Math.PI - delta;
  return delta;
}

function wrapAngle(angle: number): number {
  let value = angle % Math.PI;
  if (value < 0) value += Math.PI;
  return value;
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}

function clampInt(value: number, min: number, max: number): number {
  return value < min ? min : value > max ? max : value;
}
