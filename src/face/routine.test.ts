import { describe, expect, it } from 'vitest';
import { emptyVector, type FeatureVector } from './featureSchema';
import { INGREDIENTS, conflicts, sameFamily, type IngredientId } from './ingredients';
import { DEFAULT_ABSTAIN_ENTROPY, type ModelPrediction, type Prediction } from './model/classifier';
import {
  BARRIER_THRESHOLD,
  DEFAULT_PREFERENCES,
  FREQUENCY_LABEL,
  buildRoutine,
  type Routine,
  type RoutinePreferences,
} from './routine';
import { scoreSigns, type SignScore } from './signs';
import { resolveSkinType } from './skinType';

function prediction(index: number, classes: number, confidence = 0.85): Prediction {
  const probabilities = new Array<number>(classes).fill((1 - confidence) / (classes - 1));
  probabilities[index] = confidence;
  const entropy =
    -probabilities.reduce((sum, p) => sum + (p > 0 ? p * Math.log(p) : 0), 0) / Math.log(classes);
  return {
    label: 'x',
    index,
    probabilities,
    confidence,
    abstained: entropy > DEFAULT_ABSTAIN_ENTROPY,
    entropy,
  };
}

function model(type: number, sensitivity = 1, pigment = 1, ageing = 1): ModelPrediction {
  return {
    type: prediction(type, 4),
    sensitivity: prediction(sensitivity, 2),
    pigment: prediction(pigment, 2),
    ageing: prediction(ageing, 2),
  };
}

function routineFor(
  patch: Partial<FeatureVector>,
  typeIndex = 0,
  preferences: RoutinePreferences = DEFAULT_PREFERENCES,
  axes: [number, number, number] = [1, 1, 1],
): { routine: Routine; signs: SignScore[] } {
  const vector = { ...emptyVector(), jawlineDefinition: 0.9, ...patch };
  const signs = scoreSigns({ vector, missing: [], frameQuality: 0.9 });
  const type = resolveSkinType(model(typeIndex, axes[0], axes[1], axes[2]), signs);
  return { routine: buildRoutine(type, signs, preferences), signs };
}

function ids(routine: Routine, session: 'morning' | 'evening'): IngredientId[] {
  return routine[session].map((step) => step.ingredient.id);
}

describe('the shape of a routine', () => {
  it('always cleanses, moisturises and protects', () => {
    const { routine } = routineFor({});
    expect(routine.morning.some((step) => step.phase === 'cleanse')).toBe(true);
    expect(routine.morning.some((step) => step.phase === 'moisturise')).toBe(true);
    expect(routine.morning.some((step) => step.phase === 'protect')).toBe(true);
    expect(routine.evening.some((step) => step.phase === 'cleanse')).toBe(true);
  });

  it('puts sunscreen in the morning and never at night', () => {
    const { routine } = routineFor({});
    expect(routine.morning.at(-1)?.phase).toBe('protect');
    expect(routine.evening.some((step) => step.phase === 'protect')).toBe(false);
  });

  /**
   * A twelve-step routine abandoned in three weeks is worth less than four
   * steps kept for a year.
   */
  it('respects the step cap', () => {
    const { routine } = routineFor(
      { shineTZone: 0.9, spotDensity: 0.9, lineForeheadDensity: 0.9, underEyeDarkness: 0.9 },
      0,
      { ...DEFAULT_PREFERENCES, maxStepsPerSession: 4, experience: 'experienced' },
    );
    expect(routine.morning.length).toBeLessThanOrEqual(5);
    expect(routine.evening.length).toBeLessThanOrEqual(5);
  });

  it('recommends nothing strong when nothing was measured', () => {
    const { routine } = routineFor({});
    expect(routine.evening.some((step) => step.phase === 'treat')).toBe(false);
  });

  it('gives every step a reason tied to a measurement', () => {
    const { routine } = routineFor({ shineTZone: 0.9, shineNose: 0.9, shineForehead: 0.9 });
    for (const step of routine.evening) expect(step.reason.length).toBeGreaterThan(10);
  });

  it('labels every frequency it uses', () => {
    const { routine } = routineFor({ lesionDensityTZone: 0.9, lesionSizeMean: 0.8 }, 0);
    for (const step of routine.evening) expect(FREQUENCY_LABEL[step.frequency]).toBeTruthy();
  });
});

describe('matching the treatment to the measurement', () => {
  it('reaches for a BHA when the problem is breakouts and pores', () => {
    const { routine } = routineFor({
      lesionDensityTZone: 0.9,
      lesionDensityUZone: 0.7,
      lesionSizeMean: 0.7,
      poreDensityNose: 0.8,
      poreSizeNose: 0.8,
      poreDensityCheek: 0.7,
    });
    const treats = routine.evening.filter((step) => step.phase === 'treat');
    expect(treats.length).toBeGreaterThan(0);
    expect(['salicylicAcid', 'adapalene', 'azelaicAcid']).toContain(treats[0]?.ingredient.id);
  });

  it('reaches for a retinoid when the problem is line structure', () => {
    const { routine } = routineFor(
      {
        lineForeheadDensity: 0.9,
        lineForeheadAlignment: 0.9,
        lineForeheadLongest: 0.9,
        lineCrowsFeet: 0.9,
        lineCrowsFeetLongest: 0.8,
        lineGlabella: 0.8,
      },
      3,
      { ...DEFAULT_PREFERENCES, experience: 'some' },
      [1, 1, 0],
    );
    const treats = ids(routine, 'evening');
    expect(treats.some((id) => ['retinol', 'retinaldehyde', 'adapalene'].includes(id))).toBe(true);
  });

  it('chooses a gentler cleanser for reactive skin', () => {
    const { routine } = routineFor(
      { shineTZone: 0.9, shineNose: 0.9 },
      0,
      DEFAULT_PREFERENCES,
      [0, 1, 1],
    );
    expect(routine.morning[0]?.ingredient.id).toBe('gentleCleanser');
  });

  /**
   * On skin that marks, visible light drives pigment and a clear filter does
   * not block it. This is the single highest-value product in the routine.
   */
  it('chooses a mineral sunscreen for skin that marks', () => {
    const { routine } = routineFor({ spotDensity: 0.8 }, 0, DEFAULT_PREFERENCES, [1, 0, 1]);
    expect(ids(routine, 'morning')).toContain('mineralSunscreen');
  });

  it('does not recommend an ingredient for a problem the person does not have', () => {
    const { routine } = routineFor({ shineTZone: 0.9, shineNose: 0.9, shineForehead: 0.9 });
    expect(ids(routine, 'evening')).not.toContain('ureaTen');
  });
});

describe('the barrier gate', () => {
  const compromised = {
    flakeUZone: 1,
    flakeCheek: 1,
    flakeTZone: 0.9,
    roughnessCheek: 0.9,
    roughnessGlobal: 0.9,
  };

  it('holds every active back when the barrier reads compromised', () => {
    const { routine, signs } = routineFor(compromised, 1);
    expect(signs.find((sign) => sign.id === 'dryness')?.severity).toBeGreaterThanOrEqual(
      BARRIER_THRESHOLD,
    );
    expect(routine.barrierFirst).toBe(true);
    expect(routine.evening.some((step) => step.phase === 'treat')).toBe(false);
  });

  it('says why, and says the actives come back', () => {
    const { routine } = routineFor(compromised, 1);
    expect(routine.cautions.join(' ')).toContain('held back');
    expect(routine.omitted.some((entry) => entry.reason.includes('barrier'))).toBe(true);
  });

  it('gives a repair ramp rather than an introduction ramp', () => {
    const { routine } = routineFor(compromised, 1);
    expect(routine.ramp[0]?.instruction).toContain('Nothing else');
  });
});

describe('conflicts and scheduling', () => {
  it('never puts two conflicting actives on the same night', () => {
    const { routine } = routineFor(
      {
        lesionDensityTZone: 0.9,
        lesionSizeMean: 0.8,
        lineForeheadDensity: 0.9,
        lineForeheadLongest: 0.9,
        lineCrowsFeet: 0.9,
        spotDensity: 0.9,
        spotContrast: 0.8,
      },
      0,
      { ...DEFAULT_PREFERENCES, experience: 'experienced' },
    );
    for (const night of routine.week) {
      for (const a of night.ingredients) {
        for (const b of night.ingredients) {
          if (a !== b) expect(conflicts(a, b)).toBe(false);
        }
      }
    }
  });

  /**
   * Rest nights are for ingredients that need them. Alternating something with
   * no irritancy and no ramp halves its effect for nothing, and teaches the
   * user that the rest nights elsewhere in the plan are arbitrary.
   */
  it('runs a gentle active every night and rests an irritating one', () => {
    const gentle = routineFor({
      erythemaGlobal: 0.9,
      erythemaCheek: 0.9,
      erythemaPatchiness: 0.7,
      vesselDensity: 0.6,
    }).routine;
    const gentleNights = gentle.week.filter((night) => night.ingredients.length > 0).length;

    const harsh = routineFor(
      {
        lineForeheadDensity: 0.9,
        lineForeheadAlignment: 0.9,
        lineForeheadLongest: 0.9,
        lineCrowsFeet: 0.9,
      },
      3,
      { ...DEFAULT_PREFERENCES, experience: 'some' },
      [1, 1, 0],
    ).routine;
    const harshNights = harsh.week.filter((night) => night.ingredients.length > 0).length;

    expect(gentleNights).toBeGreaterThan(harshNights);
    expect(harsh.week.some((night) => night.note.includes('Recovery night'))).toBe(true);
  });

  it('never recommends two ingredients from the same family', () => {
    const { routine } = routineFor(
      {
        lineForeheadDensity: 0.9,
        lineForeheadAlignment: 0.9,
        lineForeheadLongest: 0.9,
        lineCrowsFeet: 0.9,
        lesionDensityTZone: 0.9,
        lesionSizeMean: 0.8,
        poreDensityNose: 0.8,
      },
      2,
      { ...DEFAULT_PREFERENCES, experience: 'experienced' },
      [1, 1, 0],
    );
    const treats = ids(routine, 'evening');
    for (const a of treats) {
      for (const b of treats) if (a !== b) expect(sameFamily(a, b)).toBe(false);
    }
  });

  it('plans all seven nights and names the recovery ones', () => {
    const { routine } = routineFor({ lesionDensityTZone: 0.9, lesionSizeMean: 0.8 });
    expect(routine.week).toHaveLength(7);
    expect(routine.week.some((night) => night.ingredients.length === 0)).toBe(true);
    for (const night of routine.week) expect(night.note.length).toBeGreaterThan(10);
  });
});

describe('preferences', () => {
  it('leaves retinoids out when asked, and says so', () => {
    const lines = {
      lineForeheadDensity: 0.9,
      lineForeheadAlignment: 0.9,
      lineForeheadLongest: 0.9,
      lineCrowsFeet: 0.9,
    };
    const { routine } = routineFor(
      lines,
      3,
      {
        ...DEFAULT_PREFERENCES,
        avoidRetinoids: true,
        experience: 'some',
      },
      [1, 1, 0],
    );

    for (const id of ids(routine, 'evening')) expect(INGREDIENTS[id].pregnancyQuery).toBeFalsy();
    expect(routine.omitted.some((entry) => entry.reason.includes('retinoids'))).toBe(true);
  });

  it('starts a beginner on one active, not two', () => {
    const patch = {
      lesionDensityTZone: 0.9,
      lesionSizeMean: 0.8,
      spotDensity: 0.9,
      spotContrast: 0.8,
      lightnessSpread: 0.8,
    };
    const beginner = routineFor(patch, 0, { ...DEFAULT_PREFERENCES, experience: 'new' });
    const experienced = routineFor(patch, 0, { ...DEFAULT_PREFERENCES, experience: 'experienced' });
    const count = (r: Routine): number => r.evening.filter((s) => s.phase === 'treat').length;
    expect(count(beginner.routine)).toBeLessThanOrEqual(count(experienced.routine));
  });

  it('keeps the harshest acid away from anyone who has not asked for it', () => {
    const { routine } = routineFor({ spotDensity: 0.9, lightnessSpread: 0.9 }, 0);
    expect(ids(routine, 'evening')).not.toContain('glycolicAcid');
  });
});

describe('cautions and the shopping list', () => {
  it('flags pregnancy for a retinoid and asks for a patch test', () => {
    const { routine } = routineFor(
      { lineForeheadDensity: 0.9, lineForeheadLongest: 0.9, lineCrowsFeet: 0.9 },
      3,
      { ...DEFAULT_PREFERENCES, experience: 'some' },
      [1, 1, 0],
    );
    const text = routine.cautions.join(' ');
    expect(text.toLowerCase()).toContain('pregnant');
    expect(text.toLowerCase()).toContain('patch test');
  });

  it('warns about picking on skin that marks', () => {
    const { routine } = routineFor({ spotDensity: 0.8 }, 0, DEFAULT_PREFERENCES, [1, 0, 1]);
    expect(routine.cautions.join(' ').toLowerCase()).toContain('picking');
  });

  it('lists what to buy in the order it goes on', () => {
    const { routine } = routineFor({ lesionDensityTZone: 0.9, lesionSizeMean: 0.8 });
    expect(routine.shopping[0]?.phase).toBe('cleanse');
    expect(routine.shopping.at(-1)?.phase).toBe('protect');
    for (const item of routine.shopping) {
      expect(item.look.length).toBeGreaterThan(0);
      expect(item.why.length).toBeGreaterThan(10);
    }
  });

  /** A recommendation you cannot interrogate is a guess. */
  it('explains what it left out', () => {
    const { routine } = routineFor({ lesionDensityTZone: 0.9 }, 0, {
      ...DEFAULT_PREFERENCES,
      avoidRetinoids: true,
    });
    expect(routine.omitted.length).toBeGreaterThan(0);
    for (const entry of routine.omitted) expect(entry.reason.length).toBeGreaterThan(10);
  });

  it('introduces one thing at a time', () => {
    const { routine } = routineFor(
      { lesionDensityTZone: 0.9, lesionSizeMean: 0.8, spotDensity: 0.9, spotContrast: 0.8 },
      0,
      { ...DEFAULT_PREFERENCES, experience: 'experienced' },
    );
    const weeks = routine.ramp.map((entry) => entry.week);
    expect([...weeks].sort((a, b) => a - b)).toEqual(weeks);
    expect(routine.ramp[0]?.instruction.toLowerCase()).toContain('only');
    for (const week of routine.ramp) expect(week.watchFor.length).toBeGreaterThan(10);
  });
});
