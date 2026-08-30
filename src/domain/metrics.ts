import type { MetricDef, MetricId, ModuleId } from './types';

/**
 * The metric catalogue. Everything the app can measure, plus the two derived
 * indices the product is actually about — most goals are ratios or severity
 * scores rather than raw numbers, so the derived entries are first-class here
 * and not a display-time afterthought.
 */
export const METRICS: Record<MetricId, MetricDef> = {
  calfLeft: {
    id: 'calfLeft',
    module: 'body',
    label: 'Calf · left',
    short: 'Calf L',
    unit: 'cm',
    decimals: 1,
    better: 'higher',
  },
  calfRight: {
    id: 'calfRight',
    module: 'body',
    label: 'Calf · right',
    short: 'Calf R',
    unit: 'cm',
    decimals: 1,
    better: 'higher',
  },
  waist: {
    id: 'waist',
    module: 'body',
    label: 'Waist',
    short: 'Waist',
    unit: 'cm',
    decimals: 1,
    better: 'lower',
  },
  shoulder: {
    id: 'shoulder',
    module: 'body',
    label: 'Shoulder',
    short: 'Shoulder',
    unit: 'cm',
    decimals: 1,
    better: 'higher',
  },
  thigh: {
    id: 'thigh',
    module: 'body',
    label: 'Thigh',
    short: 'Thigh',
    unit: 'cm',
    decimals: 1,
    better: 'higher',
  },
  calfWaistIndex: {
    id: 'calfWaistIndex',
    module: 'body',
    label: 'Calf : waist index',
    short: 'Calf:waist',
    unit: 'ratio',
    decimals: 3,
    better: 'higher',
    dropLeadingZero: true,
    derivedFrom: ['calfLeft', 'calfRight', 'waist'],
  },
  shoulderWaistIndex: {
    id: 'shoulderWaistIndex',
    module: 'body',
    label: 'Shoulder : waist',
    short: 'Shoulder:waist',
    unit: 'ratio',
    decimals: 2,
    better: 'higher',
    derivedFrom: ['shoulder', 'waist'],
  },
  lesionCount: {
    id: 'lesionCount',
    module: 'face',
    label: 'Active lesions',
    short: 'Active lesions',
    unit: 'count',
    decimals: 0,
    better: 'lower',
  },
  rednessIndex: {
    id: 'rednessIndex',
    module: 'face',
    label: 'Redness index',
    short: 'Redness index',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  pihCoverage: {
    id: 'pihCoverage',
    module: 'face',
    label: 'PIH coverage',
    short: 'PIH coverage',
    unit: 'percent',
    decimals: 1,
    better: 'lower',
  },
  textureUniformity: {
    id: 'textureUniformity',
    module: 'face',
    label: 'Texture uniformity',
    short: 'Texture uniformity',
    unit: 'percent',
    decimals: 0,
    better: 'higher',
  },
  inflammationIndex: {
    id: 'inflammationIndex',
    module: 'face',
    label: 'Inflammation index',
    short: 'Inflammation',
    unit: 'index',
    decimals: 0,
    better: 'lower',
    derivedFrom: ['lesionCount', 'rednessIndex', 'pihCoverage'],
  },
  oilinessIndex: {
    id: 'oilinessIndex',
    module: 'face',
    label: 'Oiliness',
    short: 'Oiliness',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  drynessIndex: {
    id: 'drynessIndex',
    module: 'face',
    label: 'Dryness',
    short: 'Dryness',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  poreVisibility: {
    id: 'poreVisibility',
    module: 'face',
    label: 'Pore visibility',
    short: 'Pores',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  darkCircleIndex: {
    id: 'darkCircleIndex',
    module: 'face',
    label: 'Dark circles',
    short: 'Circles',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  eyeBagIndex: {
    id: 'eyeBagIndex',
    module: 'face',
    label: 'Under-eye puffiness',
    short: 'Puffiness',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  lineIndex: {
    id: 'lineIndex',
    module: 'face',
    label: 'Line structure',
    short: 'Lines',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  evennessIndex: {
    id: 'evennessIndex',
    module: 'face',
    label: 'Tone evenness',
    short: 'Evenness',
    unit: 'index',
    decimals: 0,
    better: 'higher',
  },
  reactivityIndex: {
    id: 'reactivityIndex',
    module: 'face',
    label: 'Reactivity',
    short: 'Reactivity',
    unit: 'index',
    decimals: 0,
    better: 'lower',
  },
  skinScore: {
    id: 'skinScore',
    module: 'face',
    label: 'Skin score',
    short: 'Skin score',
    unit: 'index',
    decimals: 0,
    better: 'higher',
    derivedFrom: [
      'inflammationIndex',
      'drynessIndex',
      'evennessIndex',
      'lineIndex',
      'darkCircleIndex',
      'reactivityIndex',
    ],
  },
};

export const METRIC_IDS = Object.keys(METRICS) as MetricId[];

export function metricsForModule(module: ModuleId): MetricDef[] {
  return METRIC_IDS.map((id) => METRICS[id]).filter((metric) => metric.module === module);
}

export function isMetricId(value: string): value is MetricId {
  return Object.prototype.hasOwnProperty.call(METRICS, value);
}

/**
 * Derived values, computed from the directly measured ones.
 *
 * calf:waist uses the mean of the two calves — one leg alone is noisier than
 * the ratio deserves. The inflammation index is a 0..100 severity score
 * weighted towards active lesions, which is what the user experiences as
 * "clear or not"; redness and PIH move slower and matter less day to day.
 */
export function deriveValues(
  measured: Partial<Record<MetricId, number>>,
): Partial<Record<MetricId, number>> {
  const out: Partial<Record<MetricId, number>> = { ...measured };

  const { calfLeft, calfRight, waist, shoulder, lesionCount, rednessIndex, pihCoverage } = measured;

  if (waist !== undefined && waist > 0 && (calfLeft !== undefined || calfRight !== undefined)) {
    const calves = [calfLeft, calfRight].filter((value): value is number => value !== undefined);
    const meanCalf = calves.reduce((sum, value) => sum + value, 0) / calves.length;
    out.calfWaistIndex = meanCalf / waist;
  }

  if (waist !== undefined && waist > 0 && shoulder !== undefined) {
    out.shoulderWaistIndex = shoulder / waist;
  }

  const { drynessIndex, evennessIndex, lineIndex, darkCircleIndex, reactivityIndex } = measured;

  if (lesionCount !== undefined || rednessIndex !== undefined || pihCoverage !== undefined) {
    // Denominators are the "thoroughly inflamed" anchor for each input: 32
    // active lesions, a redness index of 64, 16% of the face covered in marks.
    const lesionPart = clamp01((lesionCount ?? 0) / 32) * 55;
    const rednessPart = clamp01((rednessIndex ?? 0) / 64) * 30;
    const pihPart = clamp01((pihCoverage ?? 0) / 16) * 15;
    out.inflammationIndex = Math.round(lesionPart + rednessPart + pihPart);
  }

  // The headline number, and the one that needs the most care.
  //
  // It is an index of this app's own signs, weighted towards the things that
  // move on a useful timescale: inflammation and dryness change in weeks, line
  // structure changes in years, so weighting them equally would produce a score
  // that never moves. Every input is optional — a scan that could not measure
  // under-eye darkness still gets a score, from what it did measure, with the
  // weights renormalised. It exists to be compared with your own previous
  // scans and it means nothing compared with anyone else's.
  const contributions: [number | undefined, number, boolean][] = [
    [out.inflammationIndex, 0.3, false],
    [drynessIndex, 0.2, false],
    [evennessIndex, 0.2, true],
    [reactivityIndex, 0.15, false],
    [darkCircleIndex, 0.08, false],
    [lineIndex, 0.07, false],
  ];

  let weighted = 0;
  let weight = 0;
  for (const [value, share, higherIsBetter] of contributions) {
    if (value === undefined || !Number.isFinite(value)) continue;
    const good = higherIsBetter ? value : 100 - value;
    weighted += clamp01(good / 100) * share;
    weight += share;
  }
  if (weight > 0) out.skinScore = Math.round((weighted / weight) * 100);

  return out;
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}

/** Formats a value the way the design writes it: ".486", "38.4", "24", "4.2". */
export function formatMetric(id: MetricId, value: number | undefined): string {
  if (value === undefined || !Number.isFinite(value)) return '—';
  const def = METRICS[id];
  const fixed = value.toFixed(def.decimals);
  return def.dropLeadingZero ? fixed.replace(/^(-?)0\./u, '$1.') : fixed;
}

/** Formats a change the way the design writes it: "+0.3", "−0.2", "+.004". */
export function formatDelta(id: MetricId, delta: number | undefined): string {
  if (delta === undefined || !Number.isFinite(delta)) return '—';
  const def = METRICS[id];
  const magnitude = Math.abs(delta).toFixed(def.decimals);
  const trimmed = def.dropLeadingZero ? magnitude.replace(/^0\./u, '.') : magnitude;
  if (Number(magnitude) === 0) return `±${trimmed}`;
  // U+2212 MINUS SIGN, not a hyphen: it lines up with the digits.
  return `${delta > 0 ? '+' : '−'}${trimmed}`;
}

export function formatPercent(delta: number | undefined): string {
  if (delta === undefined || !Number.isFinite(delta)) return '—';
  const magnitude = `${Math.abs(delta).toFixed(1)}%`;
  if (Math.abs(delta) < 0.05) return `±${magnitude}`;
  return `${delta > 0 ? '↑ ' : '↓ '}${magnitude}`;
}

export const UNIT_SUFFIX: Record<string, string> = {
  cm: ' cm',
  percent: '%',
  count: '',
  index: '',
  ratio: '',
};
