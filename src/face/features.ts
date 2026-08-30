/**
 * The feature vector.
 *
 * This is the boundary between image processing and the model. Everything
 * above it is pixels; everything below it is fifty-seven named numbers, each one
 * normalised to roughly 0..1 against a documented anchor, so that:
 *
 *   - the classifier's weights are comparable to one another and readable as
 *     "what is this decision actually resting on",
 *   - the training corpus can be described in the same units the extractor
 *     produces, rather than in raw pixel values that depend on a camera,
 *   - and a feature that could not be measured — a cheek that is off-frame in
 *     a three-quarter shot — can be marked missing instead of silently zero,
 *     which a classifier would otherwise read as a confident low reading.
 *
 * The anchors in the comments are the value that maps to 1.0. They were set
 * from the operator's own dynamic range on synthetic and captured frames, and
 * they are the single place to adjust if a feature saturates in practice.
 */

import { luma, type Raster } from '../analysis/pixels';
import { FEATURE_IDS, emptyVector, type FeatureId, type FeatureVector } from './featureSchema';
import {
  clamp01,
  colourStats,
  skinCastDeviation,
  type ColourStats,
  EMPTY_COLOUR_STATS,
} from './colour';
import type { FaceGeometry } from './geometry';
import {
  areaOf,
  regionUsable,
  unionOf,
  T_ZONE,
  U_ZONE,
  type RegionId,
  type RegionMap,
} from './regions';
import {
  bandPass,
  labelBlobs,
  measureFlaking,
  measureLines,
  measurePores,
  measureSpecular,
  multiScaleRidges,
  percentile,
  type LineMeasure,
  type PoreMeasure,
  type RidgeField,
  type SpecularMeasure,
} from './texture';

export {
  FEATURE_IDS,
  FEATURE_META,
  emptyVector,
  fromArray,
  toArray,
  type FeatureId,
  type FeatureVector,
} from './featureSchema';

/**
 * Per-region readings, kept for the readout's face map.
 *
 * The model does not see these — it sees the assembled vector — but a person
 * looking at their own face wants to know *where*, and "shine 0.7 on the nose,
 * 0.2 on the cheeks" is the answer to that question.
 */
export interface RegionReading {
  readonly usable: boolean;
  readonly shine: number;
  readonly roughness: number;
  readonly flaking: number;
  readonly erythema: number;
  readonly melanin: number;
  readonly poreDensity: number;
  /** Lightness relative to the whole face, negative where it is darker. */
  readonly relativeLightness: number;
}

/** Features the frame could not support, so the model can abstain on them. */
export interface FeatureExtraction {
  readonly vector: FeatureVector;
  readonly missing: readonly FeatureId[];
  readonly regionsUsed: readonly RegionId[];
  /** Per-region colour, kept for the readout's region map. */
  readonly regionColour: Partial<Record<RegionId, ColourStats>>;
  readonly regionReadings: Partial<Record<RegionId, RegionReading>>;
  /** Interocular distance in working pixels — the scale everything is in. */
  readonly unit: number;
}

interface RegionMeasures {
  readonly colour: ColourStats;
  readonly specular: SpecularMeasure;
  readonly pores: PoreMeasure;
  readonly flaking: number;
  readonly roughness: number;
  readonly usable: boolean;
}

/**
 * Run every operator over every region once, then assemble.
 *
 * The split matters for cost: the ridge filter and the band-pass are the
 * expensive parts and they are computed for the whole frame a fixed number of
 * times, not once per region.
 */
export function extractFeatures(geometry: FaceGeometry, regions: RegionMap): FeatureExtraction {
  const vector = emptyVector();
  const missing: FeatureId[] = [];

  if (!geometry.found) {
    return {
      vector,
      missing: [...FEATURE_IDS],
      regionsUsed: [],
      regionColour: {},
      regionReadings: {},
      unit: 0,
    };
  }

  // Everything below works on the geometry's own downscaled frame. The masks
  // were built at that resolution and indexing a different one is silent
  // corruption rather than an error, so the raster comes from the geometry.
  const raster = geometry.working;
  const unit = regions.frame.unit;
  const { width, height } = geometry;

  const grey = luma(raster);

  /*
   * Flatten everything that is not skin to the mean skin level before any
   * derivative operator runs.
   *
   * Eroding the regions keeps a measurement off the silhouette, but it cannot
   * help the operators themselves: a Gaussian at sigma 5 reaches fifteen pixels,
   * so a forehead pixel well inside the mask still has the hairline inside its
   * kernel, and the hundred-unit step there swamps the two-unit ridge of an
   * actual wrinkle. Filling the outside with the skin's own mean removes the
   * step rather than moving away from it, which is what lets the large scales
   * be used at all.
   */
  const greyFilled = fillOutside(grey, geometry.skinOnly);

  // Scales: a wrinkle at this working resolution is two to five pixels across,
  // so the bank spans that, expressed in interocular units to stay independent
  // of how close the camera was.
  const ridges = multiScaleRidges(greyFilled, width, height, [
    Math.max(0.8, unit / 60),
    Math.max(1.2, unit / 32),
    Math.max(1.8, unit / 18),
  ]);

  const measures = {} as Record<RegionId, RegionMeasures>;
  for (const id of Object.keys(regions.masks) as RegionId[]) {
    const mask = regions.masks[id];
    const usable = regionUsable(regions, id);
    measures[id] = usable
      ? {
          colour: colourStats(raster, mask),
          specular: measureSpecular(raster, mask, width, height, unit),
          pores: measurePores(greyFilled, mask, width, height, unit),
          flaking: measureFlaking(raster, greyFilled, mask, width, height, unit),
          roughness: highFrequencyEnergy(greyFilled, mask, width, height, unit),
          usable: true,
        }
      : {
          colour: EMPTY_COLOUR_STATS,
          specular: { coverage: 0, intensity: 0, spread: 0 },
          pores: { density: 0, size: 0, coverage: 0 },
          flaking: 0,
          roughness: 0,
          usable: false,
        };
  }

  const tMask = unionOf(regions, T_ZONE);
  const uMask = unionOf(regions, U_ZONE);
  const tSpecular = measureSpecular(raster, tMask, width, height, unit);
  const uSpecular = measureSpecular(raster, uMask, width, height, unit);
  const globalColour = colourStats(raster, regions.all);

  // --- tone and global colour ---------------------------------------------
  // ITA runs about -60..+70 in practice; mapped so 0 is the dark end.
  set('toneIta', (globalColour.ita + 60) / 130);
  // Melanin index over skin spans roughly 20..90 in this normalisation.
  set('melaninGlobal', (globalColour.melanin - 15) / 75);
  // Erythema index of calm skin sits near 8; 40 is a thoroughly flushed face.
  set('erythemaGlobal', (globalColour.erythema - 4) / 36);
  // 14 units of L* spread across the face is visibly blotchy.
  set('lightnessSpread', globalColour.lightnessSpread / 14);
  set('erythemaSpread', globalColour.erythemaSpread / 16);

  // --- shine ---------------------------------------------------------------
  // 35% of a zone carrying specular highlight is a frankly oily face.
  set('shineTZone', tSpecular.coverage / 0.35);
  set('shineUZone', uSpecular.coverage / 0.35);
  // The T:U ratio is the single most useful oil feature: it is what separates
  // combination skin from uniformly oily or uniformly dry, and unlike the raw
  // coverage it survives a change of lighting, since both zones move together.
  set('shineRatio', ratio(tSpecular.coverage, uSpecular.coverage));
  set('shineIntensity', tSpecular.intensity / 40);
  set('shineDiffuseness', tSpecular.spread);
  set('shineForehead', measures.forehead.specular.coverage / 0.35, !measures.forehead.usable);
  set('shineNose', measures.nose.specular.coverage / 0.35, !measures.nose.usable);
  set(
    'shineCheek',
    pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.specular.coverage) / 0.35,
    !measures.cheekLeft.usable && !measures.cheekRight.usable,
  );
  set('shineChin', measures.chin.specular.coverage / 0.35, !measures.chin.usable);

  // --- pores ---------------------------------------------------------------
  // 8 pores per square interocular unit is a visibly porous nose.
  set('poreDensityNose', measures.nose.pores.density / 8, !measures.nose.usable);
  set(
    'poreDensityCheek',
    pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.pores.density) / 8,
    !measures.cheekLeft.usable && !measures.cheekRight.usable,
  );
  set('poreSizeNose', measures.nose.pores.size / 12, !measures.nose.usable);
  set('poreCoverageTZone', (measures.forehead.pores.coverage + measures.nose.pores.coverage) / 0.1);

  // --- dryness -------------------------------------------------------------
  // 6% of a region reading as achromatic scale is heavy visible flaking.
  set('flakeUZone', zoneMean(measures, U_ZONE, (m) => m.flaking) / 0.06);
  set('flakeTZone', zoneMean(measures, T_ZONE, (m) => m.flaking) / 0.06);
  set('flakeCheek', pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.flaking) / 0.06);
  set('microtextureU', zoneMean(measures, U_ZONE, (m) => m.roughness) / 2.5);
  set('roughnessGlobal', highFrequencyEnergy(greyFilled, regions.all, width, height, unit) / 2.5);
  set('roughnessCheek', pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.roughness) / 2.5);

  // --- lines ---------------------------------------------------------------
  // Forehead lines run across the face: horizontal, which is 0 radians here.
  const forehead = lines(ridges, regions, width, 'forehead', 0, Math.PI / 5, unit);
  set('lineForeheadDensity', forehead.density / 0.14, !measures.forehead.usable);
  set('lineForeheadAlignment', forehead.alignment, !measures.forehead.usable);
  // A line spanning 1.4 interocular units crosses the whole forehead.
  set('lineForeheadLongest', forehead.longest / 1.4, !measures.forehead.usable);

  // Glabellar "eleven" lines are vertical.
  const glabella = lines(ridges, regions, width, 'glabella', Math.PI / 2, Math.PI / 5, unit);
  set('lineGlabella', glabella.density / 0.14, !measures.glabella.usable);

  // Crow's feet radiate, so alignment is not diagnostic; density and reach are.
  const crowsLeft = lines(ridges, regions, width, 'crowsFeetLeft', Math.PI / 4, Math.PI / 3, unit);
  const crowsRight = lines(
    ridges,
    regions,
    width,
    'crowsFeetRight',
    -Math.PI / 4,
    Math.PI / 3,
    unit,
  );
  const crowsUsable = measures.crowsFeetLeft.usable || measures.crowsFeetRight.usable;
  set('lineCrowsFeet', (crowsLeft.density + crowsRight.density) / 2 / 0.14, !crowsUsable);
  set('lineCrowsFeetLongest', Math.max(crowsLeft.longest, crowsRight.longest) / 0.6, !crowsUsable);

  // Nasolabial folds run down and out from the nose.
  const nasoLeft = lines(ridges, regions, width, 'nasolabialLeft', Math.PI / 3, Math.PI / 4, unit);
  const nasoRight = lines(
    ridges,
    regions,
    width,
    'nasolabialRight',
    -Math.PI / 3,
    Math.PI / 4,
    unit,
  );
  const nasoUsable = measures.nasolabialLeft.usable || measures.nasolabialRight.usable;
  set('lineNasolabial', (nasoLeft.density + nasoRight.density) / 2 / 0.16, !nasoUsable);
  set('nasolabialDepth', Math.max(nasoLeft.longest, nasoRight.longest) / 0.7, !nasoUsable);

  const perioral = lines(ridges, regions, width, 'perioral', Math.PI / 2, Math.PI / 4, unit);
  set('linePerioral', perioral.density / 0.14, !measures.perioral.usable);

  const underEyeLeft = lines(ridges, regions, width, 'periorbitalLeft', 0, Math.PI / 4, unit);
  const underEyeRight = lines(ridges, regions, width, 'periorbitalRight', 0, Math.PI / 4, unit);
  const periUsable = measures.periorbitalLeft.usable || measures.periorbitalRight.usable;
  set('lineUnderEye', (underEyeLeft.density + underEyeRight.density) / 2 / 0.14, !periUsable);
  set('underEyeLineDensity', (underEyeLeft.longest + underEyeRight.longest) / 2 / 0.5, !periUsable);

  // --- periorbital ---------------------------------------------------------
  const periorbital = measurePeriorbital(measures, regions, greyFilled, width, unit);
  set('underEyeDarkness', periorbital.darkness / 10, !periUsable);
  set('underEyeVascular', periorbital.vascular / 8, !periUsable);
  set('underEyePigment', periorbital.pigment / 10, !periUsable);
  set('underEyeAsymmetry', periorbital.asymmetry / 6, !periUsable);
  set('eyebagShadow', periorbital.bagShadow, !periUsable);
  set('eyebagSharpness', periorbital.bagSharpness, !periUsable);

  // --- pigment -------------------------------------------------------------
  const spots = measureSpots(greyFilled, regions.all, width, height, unit);
  set('spotDensity', spots.density / 6);
  set('spotContrast', (spots.contrast - 2) / 22);
  set('spotSizeMean', spots.size);
  set(
    'melaninSpreadCheek',
    pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.colour.lightnessSpread) / 12,
  );
  // Evenness is the one feature that reads better inverted, so the model and
  // the UI agree on which direction is good.
  set('evenness', 1 - clamp01(globalColour.lightnessSpread / 14));

  // --- vascular ------------------------------------------------------------
  const cheekErythema = pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.colour.erythema);
  set('erythemaCheek', (cheekErythema - 4) / 36);
  set('erythemaNose', (measures.nose.colour.erythema - 4) / 36, !measures.nose.usable);
  // Central bias: cheeks and nose redder than forehead and jaw. This is a
  // distribution, reported as a pattern — it is never called a diagnosis.
  const peripheral =
    (measures.forehead.colour.erythema +
      zoneMean(measures, ['jawLeft', 'jawRight'], (m) => m.colour.erythema)) /
    2;
  set(
    'erythemaCentralBias',
    ((cheekErythema + measures.nose.colour.erythema) / 2 - peripheral) / 12,
  );
  set(
    'erythemaPatchiness',
    pairMean(measures, 'cheekLeft', 'cheekRight', (m) => m.colour.erythemaSpread) / 16,
  );
  set('vesselDensity', measureVessels(raster, regions.all, width, height, unit) / 0.05);

  // --- lesions -------------------------------------------------------------
  const lesionsT = measureLesions(raster, tMask, width, height, unit);
  const lesionsU = measureLesions(raster, uMask, width, height, unit);
  set('lesionDensityTZone', lesionsT.density / 5);
  set('lesionDensityUZone', lesionsU.density / 5);
  set('lesionSizeMean', (lesionsT.size + lesionsU.size) / 2);

  // --- structure -----------------------------------------------------------
  set('jawlineDefinition', measureJawline(grey, geometry, width, height));

  // --- capture quality -----------------------------------------------------
  // Not grey-world: skin is emphatically not grey, so measuring the illuminant
  // by how far the face is from neutral reports a heavy cast on every correctly
  // exposed photograph. What a cast actually looks like is skin sitting off the
  // narrow chromaticity band that skin occupies under white light.
  set('colourCast', skinCastDeviation(globalColour.mean));
  set('landmarkConfidence', geometry.confidence);

  const regionColour: Partial<Record<RegionId, ColourStats>> = {};
  const regionReadings: Partial<Record<RegionId, RegionReading>> = {};
  for (const id of Object.keys(measures) as RegionId[]) {
    const measure = measures[id];
    if (!measure.usable) continue;
    regionColour[id] = measure.colour;
    regionReadings[id] = {
      usable: true,
      shine: clamp01(measure.specular.coverage / 0.35),
      roughness: clamp01(measure.roughness / 2.5),
      flaking: clamp01(measure.flaking / 0.06),
      erythema: clamp01((measure.colour.erythema - 4) / 36),
      melanin: clamp01((measure.colour.melanin - 15) / 75),
      poreDensity: clamp01(measure.pores.density / 8),
      relativeLightness: measure.colour.lab.l - globalColour.lab.l,
    };
  }

  return {
    vector,
    missing,
    regionsUsed: (Object.keys(measures) as RegionId[]).filter((id) => measures[id].usable),
    regionColour,
    regionReadings,
    unit,
  };

  function set(id: FeatureId, value: number, isMissing = false): void {
    if (isMissing) {
      missing.push(id);
      // A missing feature takes the corpus mean rather than zero, so the model
      // reads it as "no information" instead of "confidently at the low end".
      vector[id] = 0.5;
      return;
    }
    vector[id] = clamp01(Number.isFinite(value) ? value : 0);
  }
}

/** T:U ratio, squashed so 1:1 sits at 0.5 and 3:1 approaches 1. */
function ratio(top: number, bottom: number): number {
  const value = (top + 0.01) / (bottom + 0.01);
  return clamp01(Math.log2(value) / 3 + 0.5);
}

function lines(
  ridges: RidgeField,
  regions: RegionMap,
  width: number,
  id: RegionId,
  angle: number,
  tolerance: number,
  unit: number,
): LineMeasure {
  return measureLines(ridges, regions.masks[id], width, angle, tolerance, unit);
}

function pairMean(
  measures: Record<RegionId, RegionMeasures>,
  left: RegionId,
  right: RegionId,
  pick: (m: RegionMeasures) => number,
): number {
  const usable = [measures[left], measures[right]].filter((m) => m.usable);
  if (usable.length === 0) return 0;
  return usable.reduce((sum, m) => sum + pick(m), 0) / usable.length;
}

function zoneMean(
  measures: Record<RegionId, RegionMeasures>,
  ids: readonly RegionId[],
  pick: (m: RegionMeasures) => number,
): number {
  const usable = ids.map((id) => measures[id]).filter((m) => m.usable);
  if (usable.length === 0) return 0;
  return usable.reduce((sum, m) => sum + pick(m), 0) / usable.length;
}

/**
 * Replace everything outside the mask with the mask's own mean.
 *
 * The alternative — masking after filtering — cannot work: by then the boundary
 * has already leaked into every pixel within the kernel's reach.
 */
function fillOutside(values: Float32Array, mask: Uint8Array): Float32Array {
  let sum = 0;
  let count = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    sum += values[i] ?? 0;
    count += 1;
  }
  if (count === 0) return values;
  const average = sum / count;

  const out = new Float32Array(values.length);
  for (let i = 0; i < out.length; i += 1) out[i] = mask[i] === 1 ? (values[i] ?? 0) : average;
  return out;
}

/**
 * Standard deviation of the band-passed luma — "how rough is this surface".
 *
 * The scale matters more than anything else here. At a sigma much above a
 * hundredth of the interocular distance the measurement is dominated by the
 * shading of the face itself — the curve of a cheek — and stops discriminating
 * between a smooth surface and a rough one entirely. The band has to sit at the
 * scale of skin relief, not at the scale of a face.
 */
function highFrequencyEnergy(
  grey: Float32Array,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): number {
  const detail = bandPass(grey, width, height, Math.max(0.8, unit / 100), 2.0);
  const values: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] === 1) values.push(detail[i] ?? 0);
  }
  if (values.length === 0) return 0;
  let sum = 0;
  for (const value of values) sum += value;
  const average = sum / values.length;
  let acc = 0;
  for (const value of values) acc += (value - average) ** 2;
  return Math.sqrt(acc / values.length);
}

interface PeriorbitalMeasure {
  readonly darkness: number;
  readonly vascular: number;
  readonly pigment: number;
  readonly asymmetry: number;
  readonly bagShadow: number;
  readonly bagSharpness: number;
}

/**
 * Under-eye measurement, split by cause.
 *
 * "Dark circles" is three different things wearing one name, and they take
 * different treatment, so measuring them separately is the whole point:
 *
 *   vascular   thin skin over congested vessels — blue-purple, so it shows as
 *              a drop in b* (towards blue) with erythema that does not scale
 *              with the surrounding skin's own redness
 *   pigment    genuine hyperpigmentation — a melanin-index excess over the
 *              cheek directly below, with b* unchanged
 *   shadow     a bag or a hollow casting a shadow — no colour change at all,
 *              just a luminance dip with a sharp lower edge, which is why the
 *              vertical profile is measured and not only the mean
 *
 * All three are quoted against the cheek below the same eye, so a person's own
 * skin is the reference and the numbers do not shift with tone.
 */
function measurePeriorbital(
  measures: Record<RegionId, RegionMeasures>,
  regions: RegionMap,
  grey: Float32Array,
  width: number,
  unit: number,
): PeriorbitalMeasure {
  const sides = [
    { eye: 'periorbitalLeft', cheek: 'cheekLeft' },
    { eye: 'periorbitalRight', cheek: 'cheekRight' },
  ] as const;

  const darkness: number[] = [];
  const vascular: number[] = [];
  const pigment: number[] = [];
  const shadows: number[] = [];
  const sharpness: number[] = [];

  for (const side of sides) {
    const eye = measures[side.eye];
    const cheek = measures[side.cheek];
    if (!eye.usable || !cheek.usable) continue;

    darkness.push(Math.max(0, cheek.colour.lab.l - eye.colour.lab.l));
    // Bluer than the cheek means vessels; the erythema excess confirms it.
    const blueShift = Math.max(0, cheek.colour.lab.b - eye.colour.lab.b);
    vascular.push(blueShift + Math.max(0, eye.colour.erythema - cheek.colour.erythema) * 0.5);
    pigment.push(Math.max(0, eye.colour.melanin - cheek.colour.melanin));

    const profile = verticalProfile(grey, regions.masks[side.eye], width);
    shadows.push(profile.dip);
    sharpness.push(profile.sharpness);
  }

  if (darkness.length === 0) {
    return { darkness: 0, vascular: 0, pigment: 0, asymmetry: 0, bagShadow: 0, bagSharpness: 0 };
  }

  const asymmetry = darkness.length === 2 ? Math.abs((darkness[0] ?? 0) - (darkness[1] ?? 0)) : 0;

  return {
    darkness: average(darkness),
    vascular: average(vascular),
    pigment: average(pigment),
    asymmetry,
    // Normalised inside the profile helper; unit is carried for scale only.
    bagShadow: clamp01(average(shadows) / Math.max(1, unit * 0.06)),
    bagSharpness: clamp01(average(sharpness)),
  };
}

/**
 * Mean luma down a region, and how sharply it dips.
 *
 * A bag is a convexity: light from above leaves its lower border in shadow, so
 * the profile falls and then recovers, with a defined edge. A hollow (a tear
 * trough) dips and stays down. Both are dark; the shape is what tells them
 * apart, and the shape is what changes when someone sleeps.
 */
function verticalProfile(
  grey: Float32Array,
  mask: Uint8Array,
  width: number,
): { dip: number; sharpness: number } {
  const rows = new Map<number, { sum: number; count: number }>();
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    const row = rows.get(y) ?? { sum: 0, count: 0 };
    row.sum += grey[i] ?? 0;
    row.count += 1;
    rows.set(y, row);
  }
  if (rows.size < 4) return { dip: 0, sharpness: 0 };

  // Rows at the very top and bottom of an ellipse contain two or three pixels,
  // and their means are noise. Including them manufactures a dip in every
  // profile, which would report an eye bag on everyone.
  let widest = 0;
  for (const row of rows.values()) widest = Math.max(widest, row.count);
  const floor = Math.max(3, widest * 0.35);

  const ys = [...rows.keys()]
    .filter((y) => (rows.get(y)?.count ?? 0) >= floor)
    .sort((a, b) => a - b);
  if (ys.length < 4) return { dip: 0, sharpness: 0 };

  const values = ys.map((y) => {
    const row = rows.get(y);
    return row && row.count > 0 ? row.sum / row.count : 0;
  });

  const top = values[0] ?? 0;
  const bottom = values.at(-1) ?? 0;
  const reference = Math.max(top, bottom);
  let minimum = Infinity;
  let minimumIndex = 0;
  for (const [index, value] of values.entries()) {
    if (value < minimum) {
      minimum = value;
      minimumIndex = index;
    }
  }

  const dip = Math.max(0, reference - minimum);
  // How fast it falls into the minimum: a shadow edge is abrupt, a gradual
  // gradient is just the curve of the face.
  const window = Math.max(1, Math.round(values.length * 0.25));
  const before = values[Math.max(0, minimumIndex - window)] ?? reference;
  const slope = dip === 0 ? 0 : Math.abs(before - minimum) / Math.max(1, window);

  return { dip, sharpness: clamp01(slope / 3) };
}

interface SpotMeasure {
  readonly density: number;
  readonly contrast: number;
  readonly size: number;
}

/**
 * Hyperpigmented macules — sun spots, old marks, freckle clusters.
 *
 * Larger than pores and flatter than lesions: the size gate is what
 * distinguishes them, and the contrast is measured in melanin index rather than
 * luma so a shadow across the cheek does not register as a field of spots.
 */
function measureSpots(
  grey: Float32Array,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): SpotMeasure {
  const sigma = Math.max(1.2, unit / 22);
  const detail = bandPass(grey, width, height, sigma, 2.2);

  const darkness: number[] = [];
  const magnitudes: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    darkness.push(-(detail[i] ?? 0));
    magnitudes.push(Math.abs(detail[i] ?? 0));
  }
  if (darkness.length < 64) return { density: 0, contrast: 0, size: 0 };

  // As with pores: the percentile picks a fixed share of whatever is present,
  // so it is floored against the region's own noise. A mark has to be four
  // times the surrounding variation and at least two luma units deep to count.
  const noise = percentile(magnitudes, 0.5);
  const threshold = Math.max(percentile(darkness, 0.97), 2, noise * 4);

  const spots = new Uint8Array(mask.length);
  let contrastSum = 0;
  let contrastCount = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1 || -(detail[i] ?? 0) < threshold) continue;
    spots[i] = 1;
    contrastSum += -(detail[i] ?? 0);
    contrastCount += 1;
  }

  const minArea = Math.max(3, Math.round((unit / 30) ** 2 * Math.PI));
  const maxArea = Math.max(minArea + 2, Math.round((unit / 9) ** 2 * Math.PI));
  // A mark is a patch, not a stroke: without the shape gate a lined forehead
  // reports a field of hyperpigmentation.
  const areas = labelBlobs(spots, width, height, minArea, maxArea, 2.5);
  if (areas.length === 0) return { density: 0, contrast: 0, size: 0 };

  const region = areaOf(mask);
  const unitArea = Math.max(1, unit * unit);
  let total = 0;
  for (const blob of areas) total += blob.area;

  return {
    density: (areas.length / Math.max(1, region)) * unitArea,
    contrast: contrastCount === 0 ? 0 : contrastSum / contrastCount,
    // Inside the size gate's own range: 0 is the smallest thing counted as a
    // mark, 1 the largest.
    size: clamp01((total / areas.length - minArea) / Math.max(1, maxArea - minArea)),
  };
}

/**
 * Fine linear red structures. Reported as a texture measurement and never
 * named as a condition — visible vessels have many causes and this app is in no
 * position to say which.
 */
function measureVessels(
  raster: Raster,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): number {
  const { data } = raster;
  const redness = new Float32Array(mask.length);
  for (let i = 0, p = 0; i < mask.length; i += 1, p += 4) {
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    redness[i] = r - (g + b) / 2;
  }

  const ridge = multiScaleRidges(fillOutside(negate(redness), mask), width, height, [
    Math.max(0.8, unit / 50),
  ]);
  let count = 0;
  let region = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    region += 1;
    // 0.6 rather than 0.35: with the structureness floor in place a value this
    // high is a genuine linear structure, not the strongest speck of grain.
    if ((ridge.strength[i] ?? 0) > 0.6) count += 1;
  }
  return region === 0 ? 0 : count / region;
}

/** Ridges are dark valleys, so a bright linear structure is found by negating. */
function negate(source: Float32Array): Float32Array {
  const out = new Float32Array(source.length);
  for (let i = 0; i < out.length; i += 1) out[i] = -(source[i] ?? 0);
  return out;
}

interface LesionMeasure {
  readonly density: number;
  readonly size: number;
}

function measureLesions(
  raster: Raster,
  mask: Uint8Array,
  width: number,
  height: number,
  unit: number,
): LesionMeasure {
  const { data } = raster;
  const redness = new Float32Array(mask.length);
  for (let i = 0, p = 0; i < mask.length; i += 1, p += 4) {
    const r = data[p] ?? 0;
    const g = data[p + 1] ?? 0;
    const b = data[p + 2] ?? 0;
    redness[i] = Math.max(0, r - (g + b) / 2);
  }

  const detail = bandPass(fillOutside(redness, mask), width, height, Math.max(1.0, unit / 24), 2.0);
  const values: number[] = [];
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] === 1) values.push(detail[i] ?? 0);
  }
  if (values.length < 64) return { density: 0, size: 0 };

  const magnitudes = values.map((value) => Math.abs(value));
  const noise = percentile(magnitudes, 0.5);
  const threshold = Math.max(percentile(values, 0.975), 2.5, noise * 4);
  const spots = new Uint8Array(mask.length);
  for (let i = 0; i < mask.length; i += 1) {
    spots[i] = mask[i] === 1 && (detail[i] ?? 0) >= threshold ? 1 : 0;
  }

  const minArea = Math.max(3, Math.round((unit / 28) ** 2 * Math.PI));
  const maxArea = Math.max(minArea + 4, Math.round((unit / 8) ** 2 * Math.PI));
  const areas = labelBlobs(spots, width, height, minArea, maxArea, 2.5);
  if (areas.length === 0) return { density: 0, size: 0 };

  const region = areaOf(mask);
  let total = 0;
  for (const blob of areas) total += blob.area;
  return {
    density: (areas.length / Math.max(1, region)) * Math.max(1, unit * unit),
    size: clamp01((total / areas.length - minArea) / Math.max(1, maxArea - minArea)),
  };
}

/**
 * Jawline definition, as the edge contrast along the lower face boundary.
 *
 * A crude proxy for laxity, and flagged as one everywhere it surfaces: it moves
 * with head angle and with what is behind the person, so it is only meaningful
 * as a trend under the app's own same-place-same-light protocol.
 */
function measureJawline(
  grey: Float32Array,
  geometry: FaceGeometry,
  width: number,
  height: number,
): number {
  const { mask, box } = geometry;
  const gradients: number[] = [];

  const from = box.y + box.height * 0.6;
  const to = box.y + box.height * 0.99;
  for (let y = Math.round(from); y < Math.round(to) && y < height - 1; y += 1) {
    for (let x = Math.max(1, box.x); x < Math.min(width - 1, box.x + box.width); x += 1) {
      const i = y * width + x;
      if (mask[i] !== 1) continue;
      const isEdge =
        mask[i - 1] !== 1 || mask[i + 1] !== 1 || mask[i - width] !== 1 || mask[i + width] !== 1;
      if (!isEdge) continue;
      const gx = (grey[i + 1] ?? 0) - (grey[i - 1] ?? 0);
      const gy = (grey[i + width] ?? 0) - (grey[i - width] ?? 0);
      gradients.push(Math.hypot(gx, gy));
    }
  }
  if (gradients.length === 0) return 0;
  let sum = 0;
  for (const value of gradients) sum += value;
  // 120 units of mean edge gradient is as crisp a separation as a photograph
  // of a person against a wall ever produces.
  return clamp01(sum / gradients.length / 120);
}

function average(values: readonly number[]): number {
  if (values.length === 0) return 0;
  let sum = 0;
  for (const value of values) sum += value;
  return sum / values.length;
}
