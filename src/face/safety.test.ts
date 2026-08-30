import { describe, expect, it } from 'vitest';
import { emptyVector, type FeatureVector } from './featureSchema';
import {
  NOT_A_DIAGNOSIS,
  NOT_A_SCREENER,
  ROUTINE_NOTE,
  STANDING_NOTES,
  assessReliability,
  isBlocked,
  referralsFor,
} from './safety';
import { scoreSigns } from './signs';

function signsOf(patch: Partial<FeatureVector> = {}) {
  return scoreSigns({
    vector: { ...emptyVector(), jawlineDefinition: 0.9, ...patch },
    missing: [],
    frameQuality: 0.9,
  });
}

function vectorOf(patch: Partial<FeatureVector> = {}): FeatureVector {
  return { ...emptyVector(), jawlineDefinition: 0.9, ...patch };
}

describe('standing notes', () => {
  it('says plainly that this is not a diagnosis', () => {
    expect(STANDING_NOTES).toContain(NOT_A_DIAGNOSIS);
    expect(NOT_A_DIAGNOSIS.toLowerCase()).toContain('never names a condition');
  });

  /**
   * The most important sentence in the app. A face scanner is exactly the thing
   * someone would assume checks moles, and it does not.
   */
  it('says plainly that it does not screen for skin cancer', () => {
    expect(STANDING_NOTES).toContain(NOT_A_SCREENER);
    expect(NOT_A_SCREENER.toLowerCase()).toContain('skin cancer');
    expect(NOT_A_SCREENER.toLowerCase()).toContain('clinician');
  });

  it('is short enough to be read', () => {
    expect(STANDING_NOTES.length).toBeLessThanOrEqual(5);
  });

  it('tells the routine reader that these are ingredients and not brands', () => {
    expect(ROUTINE_NOTE.toLowerCase()).toContain('never brands');
    expect(ROUTINE_NOTE.toLowerCase()).toContain('patch test');
  });
});

describe('referrals', () => {
  it('says nothing when there is nothing to say', () => {
    expect(referralsFor(signsOf(), vectorOf())).toHaveLength(0);
  });

  it('refers a heavy inflammatory load, and says why quickly matters', () => {
    const patch = {
      lesionDensityTZone: 1,
      lesionDensityUZone: 1,
      lesionSizeMean: 1,
      erythemaPatchiness: 0.8,
    };
    const referrals = referralsFor(signsOf(patch), vectorOf(patch));
    const inflammatory = referrals.find((entry) => entry.id === 'inflammatory-load');
    expect(inflammatory?.urgency).toBe('soon');
    expect(inflammatory?.body.toLowerCase()).toContain('scarring');
  });

  /**
   * A pattern is described and never named. Several different things look like
   * this, and telling them apart needs an examination.
   */
  it('describes a central vascular pattern without naming a condition', () => {
    const patch = {
      erythemaGlobal: 0.9,
      erythemaCheek: 0.9,
      erythemaNose: 0.9,
      erythemaCentralBias: 0.8,
      vesselDensity: 0.8,
    };
    const referrals = referralsFor(signsOf(patch), vectorOf(patch));
    const vascular = referrals.find((entry) => entry.id === 'central-vascular');
    expect(vascular).toBeDefined();
    expect(vascular?.body.toLowerCase()).not.toContain('rosacea');
    expect(vascular?.body.toLowerCase()).toContain('will not say what that is');
  });

  it('refers persistent barrier failure', () => {
    const patch = {
      erythemaPatchiness: 1,
      vesselDensity: 1,
      erythemaSpread: 1,
      roughnessCheek: 1,
      flakeCheek: 1,
      flakeUZone: 1,
      flakeTZone: 0.9,
      roughnessGlobal: 0.9,
    };
    const referrals = referralsFor(signsOf(patch), vectorOf(patch));
    expect(referrals.some((entry) => entry.id === 'barrier-failure')).toBe(true);
  });

  it('notices a lopsided under-eye reading and suggests checking it again first', () => {
    const patch = { underEyeAsymmetry: 0.9 };
    const referrals = referralsFor(signsOf(patch), vectorOf(patch));
    const asymmetry = referrals.find((entry) => entry.id === 'periorbital-asymmetry');
    expect(asymmetry?.body.toLowerCase()).toContain('lighting');
  });

  it('gives every referral a reason and a benefit', () => {
    const patch = { lesionDensityTZone: 1, lesionDensityUZone: 1, lesionSizeMean: 1 };
    for (const referral of referralsFor(signsOf(patch), vectorOf(patch))) {
      expect(referral.headline.length).toBeGreaterThan(10);
      expect(referral.body.length).toBeGreaterThan(60);
    }
  });
});

describe('reliability', () => {
  it('passes a clean frame', () => {
    const findings = assessReliability(
      vectorOf({
        roughnessGlobal: 0.4,
        evenness: 0.6,
        poreDensityCheek: 0.3,
        poreCoverageTZone: 0.3,
        lightnessSpread: 0.4,
        landmarkConfidence: 0.9,
      }),
      { quality: 0.85, sharpness: 0.8 },
      14,
    );
    expect(isBlocked(findings)).toBe(false);
  });

  /**
   * A filter and foundation both make skin measure better than it is, and a
   * routine built on a flattered reading is worse than no routine. Warning and
   * continuing would still put a skin type and a shopping list on the screen,
   * which is what people would read — so these block.
   */
  it('refuses a frame with no surface texture at all', () => {
    const findings = assessReliability(
      vectorOf({ roughnessGlobal: 0.02, evenness: 0.95, poreDensityCheek: 0.01 }),
      { quality: 0.9, sharpness: 0.8 },
      15,
    );
    expect(findings.some((entry) => entry.issue === 'filter')).toBe(true);
    expect(isBlocked(findings)).toBe(true);
  });

  it('refuses a frame that reads as covered', () => {
    const findings = assessReliability(
      vectorOf({
        poreCoverageTZone: 0.05,
        evenness: 0.8,
        roughnessGlobal: 0.15,
        lightnessSpread: 0.15,
      }),
      { quality: 0.9, sharpness: 0.8 },
      15,
    );
    expect(findings.some((entry) => entry.issue === 'makeup')).toBe(true);
    expect(isBlocked(findings)).toBe(true);
  });

  it('refuses a soft frame, because softness flatters', () => {
    const findings = assessReliability(
      vectorOf({ roughnessGlobal: 0.4, evenness: 0.5 }),
      { quality: 0.6, sharpness: 0.1 },
      15,
    );
    const soft = findings.find((entry) => entry.issue === 'soft');
    expect(soft?.blocking).toBe(true);
    expect(soft?.message.toLowerCase()).toContain('flattering');
  });

  it('warns about a colour cast without refusing the scan', () => {
    const findings = assessReliability(
      vectorOf({ roughnessGlobal: 0.4, evenness: 0.5, colourCast: 0.8 }),
      { quality: 0.85, sharpness: 0.8 },
      15,
    );
    const cast = findings.find((entry) => entry.issue === 'colourCast');
    expect(cast?.blocking).toBe(false);
    expect(isBlocked(findings)).toBe(false);
  });

  it('warns when the landmarks were uncertain', () => {
    const findings = assessReliability(
      vectorOf({ roughnessGlobal: 0.4, evenness: 0.5, landmarkConfidence: 0.2 }),
      { quality: 0.85, sharpness: 0.8 },
      15,
    );
    expect(findings.some((entry) => entry.issue === 'landmarks')).toBe(true);
  });

  it('says when much of the face was out of frame', () => {
    const findings = assessReliability(
      vectorOf({ roughnessGlobal: 0.4, evenness: 0.5, landmarkConfidence: 0.9 }),
      { quality: 0.85, sharpness: 0.8 },
      4,
    );
    const coverage = findings.find((entry) => entry.issue === 'coverage');
    expect(coverage?.blocking).toBe(false);
    expect(coverage?.message.toLowerCase()).toContain('unmeasured');
  });

  it('tells the user what to do about each problem', () => {
    const findings = assessReliability(
      vectorOf({ roughnessGlobal: 0.01, evenness: 0.95 }),
      { quality: 0.3, sharpness: 0.1 },
      3,
    );
    for (const finding of findings) expect(finding.message.length).toBeGreaterThan(40);
  });
});
