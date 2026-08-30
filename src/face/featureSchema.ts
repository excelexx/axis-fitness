/**
 * The feature contract.
 *
 * Names, order, human labels and grouping — everything the extractor and the
 * model have to agree on, and nothing else. This module deliberately imports
 * nothing: it is the one piece shared between the image pipeline (which needs a
 * browser's typed arrays and a raster) and the trainer (which runs in Node and
 * must never pull the pipeline in behind it).
 *
 * The order of `FEATURE_IDS` is the order of the model's input vector. Changing
 * it invalidates the checked-in weights, so the trainer writes the length into
 * `weights.ts` and the loader refuses a mismatch rather than silently reading
 * the wrong column.
 */

export const FEATURE_IDS = [
  // --- tone and global colour ---------------------------------------------
  'toneIta',
  'melaninGlobal',
  'erythemaGlobal',
  'lightnessSpread',
  'erythemaSpread',
  // --- shine ---------------------------------------------------------------
  'shineTZone',
  'shineUZone',
  'shineRatio',
  'shineIntensity',
  'shineDiffuseness',
  'shineForehead',
  'shineNose',
  'shineCheek',
  'shineChin',
  // --- pores ---------------------------------------------------------------
  'poreDensityNose',
  'poreDensityCheek',
  'poreSizeNose',
  'poreCoverageTZone',
  // --- dryness -------------------------------------------------------------
  'flakeUZone',
  'flakeTZone',
  'flakeCheek',
  'microtextureU',
  'roughnessGlobal',
  'roughnessCheek',
  // --- lines ---------------------------------------------------------------
  'lineForeheadDensity',
  'lineForeheadAlignment',
  'lineForeheadLongest',
  'lineGlabella',
  'lineCrowsFeet',
  'lineCrowsFeetLongest',
  'lineNasolabial',
  'linePerioral',
  'lineUnderEye',
  // --- periorbital ---------------------------------------------------------
  'underEyeDarkness',
  'underEyeVascular',
  'underEyePigment',
  'underEyeAsymmetry',
  'eyebagShadow',
  'eyebagSharpness',
  'underEyeLineDensity',
  // --- pigment -------------------------------------------------------------
  'spotDensity',
  'spotContrast',
  'spotSizeMean',
  'melaninSpreadCheek',
  'evenness',
  // --- vascular and inflammatory ------------------------------------------
  'erythemaCheek',
  'erythemaNose',
  'erythemaCentralBias',
  'erythemaPatchiness',
  'vesselDensity',
  // --- lesions -------------------------------------------------------------
  'lesionDensityTZone',
  'lesionDensityUZone',
  'lesionSizeMean',
  // --- structure -----------------------------------------------------------
  'jawlineDefinition',
  'nasolabialDepth',
  // --- capture quality (used to gate, never to diagnose) -------------------
  'colourCast',
  'landmarkConfidence',
] as const;

export type FeatureId = (typeof FEATURE_IDS)[number];

export type FeatureVector = Record<FeatureId, number>;

export const FEATURE_GROUPS = [
  'tone',
  'shine',
  'pores',
  'dryness',
  'lines',
  'periorbital',
  'pigment',
  'vascular',
  'lesions',
  'structure',
  'capture',
] as const;

export type FeatureGroup = (typeof FEATURE_GROUPS)[number];

export interface FeatureMeta {
  readonly label: string;
  readonly group: FeatureGroup;
  /** Plain-language anchor for what a value of 1.0 means. */
  readonly high: string;
}

/**
 * What each feature means in words. Used by the readout's explanation panel,
 * which lists the features that actually drove a reading — a model that cannot
 * say why it decided something has no business telling anyone what to buy.
 */
export const FEATURE_META: Record<FeatureId, FeatureMeta> = {
  toneIta: { label: 'Skin tone', group: 'tone', high: 'a very light tone' },
  melaninGlobal: { label: 'Melanin index', group: 'tone', high: 'a deeply pigmented tone' },
  erythemaGlobal: { label: 'Overall redness', group: 'tone', high: 'a thoroughly flushed face' },
  lightnessSpread: { label: 'Tone variation', group: 'tone', high: 'visibly blotchy skin' },
  erythemaSpread: { label: 'Redness variation', group: 'tone', high: 'patchy, uneven redness' },

  shineTZone: { label: 'T-zone shine', group: 'shine', high: 'an openly oily T-zone' },
  shineUZone: { label: 'Cheek and jaw shine', group: 'shine', high: 'oil across the outer face' },
  shineRatio: { label: 'T-zone vs cheeks', group: 'shine', high: 'oil concentrated in the centre' },
  shineIntensity: { label: 'Shine intensity', group: 'shine', high: 'strong highlights' },
  shineDiffuseness: {
    label: 'Shine spread',
    group: 'shine',
    high: 'a broad film rather than a lamp reflection',
  },
  shineForehead: { label: 'Forehead shine', group: 'shine', high: 'an oily forehead' },
  shineNose: { label: 'Nose shine', group: 'shine', high: 'an oily nose' },
  shineCheek: { label: 'Cheek shine', group: 'shine', high: 'oily cheeks' },
  shineChin: { label: 'Chin shine', group: 'shine', high: 'an oily chin' },

  poreDensityNose: { label: 'Pores · nose', group: 'pores', high: 'a visibly porous nose' },
  poreDensityCheek: {
    label: 'Pores · cheeks',
    group: 'pores',
    high: 'visible pores on the cheeks',
  },
  poreSizeNose: { label: 'Pore size', group: 'pores', high: 'noticeably enlarged pores' },
  poreCoverageTZone: { label: 'Pore coverage', group: 'pores', high: 'pores across the T-zone' },

  flakeUZone: {
    label: 'Flaking · cheeks and jaw',
    group: 'dryness',
    high: 'heavy visible flaking',
  },
  flakeTZone: {
    label: 'Flaking · T-zone',
    group: 'dryness',
    high: 'flaking in the centre of the face',
  },
  flakeCheek: { label: 'Flaking · cheeks', group: 'dryness', high: 'flaking cheeks' },
  microtextureU: {
    label: 'Fine texture · outer face',
    group: 'dryness',
    high: 'dehydration texture',
  },
  roughnessGlobal: {
    label: 'Surface roughness',
    group: 'dryness',
    high: 'a rough surface overall',
  },
  roughnessCheek: { label: 'Cheek roughness', group: 'dryness', high: 'rough cheeks' },

  lineForeheadDensity: { label: 'Forehead lines', group: 'lines', high: 'a well-lined forehead' },
  lineForeheadAlignment: {
    label: 'Forehead line direction',
    group: 'lines',
    high: 'lines running horizontally, as real ones do',
  },
  lineForeheadLongest: {
    label: 'Longest forehead line',
    group: 'lines',
    high: 'a line crossing the whole forehead',
  },
  lineGlabella: { label: 'Lines between brows', group: 'lines', high: 'deep frown lines' },
  lineCrowsFeet: {
    label: "Crow's feet",
    group: 'lines',
    high: 'well-established eye-corner lines',
  },
  lineCrowsFeetLongest: {
    label: "Crow's feet reach",
    group: 'lines',
    high: 'lines extending onto the temple',
  },
  lineNasolabial: { label: 'Smile lines', group: 'lines', high: 'pronounced nose-to-mouth folds' },
  linePerioral: {
    label: 'Lines around the mouth',
    group: 'lines',
    high: 'established perioral lines',
  },
  lineUnderEye: { label: 'Under-eye lines', group: 'lines', high: 'crepey under-eye texture' },

  underEyeDarkness: {
    label: 'Under-eye darkness',
    group: 'periorbital',
    high: 'a marked shadow under the eyes',
  },
  underEyeVascular: {
    label: 'Under-eye · vascular',
    group: 'periorbital',
    high: 'blue-purple congestion showing through',
  },
  underEyePigment: {
    label: 'Under-eye · pigment',
    group: 'periorbital',
    high: 'genuine pigmentation under the eye',
  },
  underEyeAsymmetry: {
    label: 'Left / right difference',
    group: 'periorbital',
    high: 'one side much darker than the other',
  },
  eyebagShadow: {
    label: 'Eye bag shadow',
    group: 'periorbital',
    high: 'a pronounced under-eye bag',
  },
  eyebagSharpness: {
    label: 'Eye bag edge',
    group: 'periorbital',
    high: 'a sharply defined lower border',
  },
  underEyeLineDensity: {
    label: 'Under-eye creping',
    group: 'periorbital',
    high: 'fine lines under the eye',
  },

  spotDensity: { label: 'Marks and spots', group: 'pigment', high: 'many discrete marks' },
  spotContrast: { label: 'Mark contrast', group: 'pigment', high: 'strongly contrasted marks' },
  spotSizeMean: {
    label: 'Mark size',
    group: 'pigment',
    high: 'large patches rather than freckles',
  },
  melaninSpreadCheek: {
    label: 'Cheek pigment spread',
    group: 'pigment',
    high: 'uneven pigment on the cheeks',
  },
  evenness: { label: 'Tone evenness', group: 'pigment', high: 'a very even tone' },

  erythemaCheek: { label: 'Cheek redness', group: 'vascular', high: 'red cheeks' },
  erythemaNose: { label: 'Nose redness', group: 'vascular', high: 'a red nose' },
  erythemaCentralBias: {
    label: 'Central redness pattern',
    group: 'vascular',
    high: 'redness concentrated centrally',
  },
  erythemaPatchiness: {
    label: 'Redness patchiness',
    group: 'vascular',
    high: 'blotchy rather than even redness',
  },
  vesselDensity: { label: 'Fine vessels', group: 'vascular', high: 'visible fine vessels' },

  lesionDensityTZone: {
    label: 'Breakouts · T-zone',
    group: 'lesions',
    high: 'active breakouts in the T-zone',
  },
  lesionDensityUZone: {
    label: 'Breakouts · cheeks and jaw',
    group: 'lesions',
    high: 'active breakouts on the outer face',
  },
  lesionSizeMean: { label: 'Breakout size', group: 'lesions', high: 'large inflamed lesions' },

  jawlineDefinition: {
    label: 'Jawline definition',
    group: 'structure',
    high: 'a crisply defined jawline',
  },
  nasolabialDepth: { label: 'Smile line depth', group: 'structure', high: 'a deep, long fold' },

  colourCast: { label: 'Colour cast', group: 'capture', high: 'a strong cast on the light' },
  landmarkConfidence: {
    label: 'Landmark confidence',
    group: 'capture',
    high: 'eyes and mouth located cleanly',
  },
};

export function emptyVector(): FeatureVector {
  const vector = {} as FeatureVector;
  for (const id of FEATURE_IDS) vector[id] = 0;
  return vector;
}

export function toArray(vector: FeatureVector): number[] {
  return FEATURE_IDS.map((id) => vector[id]);
}

export function fromArray(values: readonly number[]): FeatureVector {
  const vector = emptyVector();
  FEATURE_IDS.forEach((id, index) => {
    vector[id] = values[index] ?? 0;
  });
  return vector;
}

/** Features grouped for display, in the order the readout shows them. */
export function featuresByGroup(): Record<FeatureGroup, FeatureId[]> {
  const out = {} as Record<FeatureGroup, FeatureId[]>;
  for (const group of FEATURE_GROUPS) out[group] = [];
  for (const id of FEATURE_IDS) out[FEATURE_META[id].group].push(id);
  return out;
}
