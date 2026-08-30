import { describe, expect, it } from 'vitest';
import { SIGN_IDS, type SignId } from './signs';
import {
  EVIDENCE_LABEL,
  EVIDENCE_NOTE,
  INGREDIENTS,
  INGREDIENT_IDS,
  PHASE_LABEL,
  PHASE_ORDER,
  conflicts,
  forSign,
  sameFamily,
} from './ingredients';

describe('the catalogue', () => {
  it('is internally consistent', () => {
    for (const id of INGREDIENT_IDS) {
      const ingredient = INGREDIENTS[id];
      expect(ingredient.id).toBe(id);
      expect(ingredient.name.length).toBeGreaterThan(0);
      expect(ingredient.inci.length).toBeGreaterThan(0);
      // "2%." is a complete answer for some ingredients and a useless one for
      // others, so the shape of `look` is not worth asserting beyond presence.
      expect(ingredient.look.length).toBeGreaterThan(0);
      expect(ingredient.use.length).toBeGreaterThan(10);
      expect(PHASE_ORDER).toContain(ingredient.phase);
      expect(ingredient.irritancy).toBeGreaterThanOrEqual(0);
      expect(ingredient.irritancy).toBeLessThanOrEqual(3);
    }
  });

  it('only claims to treat signs the app measures', () => {
    for (const id of INGREDIENT_IDS) {
      for (const sign of Object.keys(INGREDIENTS[id].treats) as SignId[]) {
        expect(SIGN_IDS).toContain(sign);
      }
    }
  });

  it('keeps every treatment strength inside 0..1', () => {
    for (const id of INGREDIENT_IDS) {
      for (const strength of Object.values(INGREDIENTS[id].treats)) {
        expect(strength).toBeGreaterThan(0);
        expect(strength).toBeLessThanOrEqual(1);
      }
    }
  });

  it('only names ingredients that exist as conflicts', () => {
    for (const id of INGREDIENT_IDS) {
      for (const other of INGREDIENTS[id].conflicts) expect(INGREDIENT_IDS).toContain(other);
    }
  });

  it('never conflicts with itself', () => {
    for (const id of INGREDIENT_IDS) expect(INGREDIENTS[id].conflicts).not.toContain(id);
  });

  /**
   * Brands are not recommended anywhere, because a brand recommendation from
   * something that has never seen the formulation, the concentration or the
   * price is fabrication. Everything here is an ingredient or a category.
   */
  it('names no brands', () => {
    const text = INGREDIENT_IDS.map((id) => `${INGREDIENTS[id].name} ${INGREDIENTS[id].look}`)
      .join(' ')
      .toLowerCase();
    for (const brand of ['cerave', 'la roche', 'the ordinary', 'paula', 'neutrogena', 'olay']) {
      expect(text).not.toContain(brand);
    }
  });

  it('quotes no prices', () => {
    for (const id of INGREDIENT_IDS) {
      const ingredient = INGREDIENTS[id];
      const text = `${ingredient.look} ${ingredient.use} ${ingredient.note ?? ''}`;
      expect(text).not.toMatch(/[$£€]\s?\d/u);
    }
  });
});

describe('safety flags', () => {
  it('flags every retinoid for pregnancy', () => {
    for (const id of ['retinol', 'retinaldehyde', 'adapalene'] as const) {
      expect(INGREDIENTS[id].pregnancyQuery).toBe(true);
    }
  });

  it('does not flag things that need no flag', () => {
    for (const id of ['ceramides', 'glycerin', 'niacinamide', 'panthenol'] as const) {
      expect(INGREDIENTS[id].pregnancyQuery).toBeUndefined();
      expect(INGREDIENTS[id].irritancy).toBe(0);
    }
  });

  it('keeps exfoliating acids off a damaged barrier', () => {
    for (const id of ['glycolicAcid', 'lacticAcid', 'salicylicAcid', 'retinol'] as const) {
      expect(INGREDIENTS[id].avoidOnDamagedBarrier).toBe(true);
    }
  });

  it('gives every irritating ingredient a ramp', () => {
    for (const id of INGREDIENT_IDS) {
      if (INGREDIENTS[id].irritancy >= 2) expect(INGREDIENTS[id].rampWeeks).toBeGreaterThan(0);
    }
  });
});

describe('families', () => {
  it('groups the ingredients that do the same job', () => {
    expect(sameFamily('retinol', 'adapalene')).toBe(true);
    expect(sameFamily('glycolicAcid', 'lacticAcid')).toBe(true);
    expect(sameFamily('ascorbicAcid', 'ascorbylGlucoside')).toBe(true);
  });

  it('does not group ingredients that complement each other', () => {
    expect(sameFamily('retinol', 'niacinamide')).toBe(false);
    expect(sameFamily('salicylicAcid', 'glycolicAcid')).toBe(false);
    expect(sameFamily('ceramides', 'glycerin')).toBe(false);
  });

  /**
   * The case that motivated the field: these two overlap on well under half of
   * what they treat, so a similarity threshold loose enough to catch them
   * catches things that genuinely belong together.
   */
  it('catches a pair a similarity threshold would miss', () => {
    const shared = Object.keys(INGREDIENTS.retinol.treats).filter(
      (sign) => sign in INGREDIENTS.adapalene.treats,
    );
    expect(shared.length).toBeLessThan(Object.keys(INGREDIENTS.retinol.treats).length);
    expect(sameFamily('retinol', 'adapalene')).toBe(true);
  });
});

describe('conflicts', () => {
  it('is symmetric even where only one side declares it', () => {
    expect(conflicts('retinol', 'salicylicAcid')).toBe(true);
    expect(conflicts('salicylicAcid', 'retinol')).toBe(true);
  });

  it('keeps a retinoid and an acid apart', () => {
    expect(conflicts('adapalene', 'glycolicAcid')).toBe(true);
    expect(conflicts('retinaldehyde', 'lacticAcid')).toBe(true);
  });

  it('keeps benzoyl peroxide away from retinol and vitamin C', () => {
    expect(conflicts('benzoylPeroxide', 'retinol')).toBe(true);
    expect(conflicts('benzoylPeroxide', 'ascorbicAcid')).toBe(true);
  });

  /**
   * The vitamin C and niacinamide "conflict" comes from a stability experiment
   * at temperatures a face never reaches. Repeating it would be repeating
   * folklore, so the catalogue says so instead.
   */
  it('does not repeat the vitamin C and niacinamide folklore', () => {
    expect(conflicts('ascorbicAcid', 'niacinamide')).toBe(false);
    expect(INGREDIENTS.niacinamide.note?.toLowerCase()).toContain('does not');
  });

  it('leaves barrier ingredients compatible with everything', () => {
    for (const id of INGREDIENT_IDS) {
      expect(conflicts('ceramides', id)).toBe(false);
      expect(conflicts('glycerin', id)).toBe(false);
    }
  });
});

describe('evidence tiers', () => {
  it('labels and explains each tier', () => {
    for (const tier of ['strong', 'moderate', 'limited'] as const) {
      expect(EVIDENCE_LABEL[tier].length).toBeGreaterThan(0);
      expect(EVIDENCE_NOTE[tier].length).toBeGreaterThan(10);
    }
  });

  it('puts sunscreen and retinoids in the strong tier', () => {
    expect(INGREDIENTS.mineralSunscreen.evidence).toBe('strong');
    expect(INGREDIENTS.retinol.evidence).toBe('strong');
  });

  it('is honest about the thin ones', () => {
    expect(INGREDIENTS.peptides.evidence).toBe('limited');
    expect(INGREDIENTS.bakuchiol.evidence).toBe('limited');
    expect(INGREDIENTS.caffeine.evidence).toBe('limited');
  });
});

describe('lookup by sign', () => {
  it('returns the strongest treatments first', () => {
    const forBreakouts = forSign('breakouts');
    expect(forBreakouts.length).toBeGreaterThan(2);
    const strengths = forBreakouts.map((ingredient) => ingredient.treats.breakouts ?? 0);
    expect([...strengths].sort((a, b) => b - a)).toEqual(strengths);
  });

  it('finds something for every sign the app scores, or nothing at all', () => {
    for (const sign of SIGN_IDS) {
      for (const ingredient of forSign(sign)) {
        expect(ingredient.treats[sign] ?? 0).toBeGreaterThanOrEqual(0.3);
      }
    }
  });

  it('labels every phase for display', () => {
    for (const phase of PHASE_ORDER) expect(PHASE_LABEL[phase].length).toBeGreaterThan(0);
  });

  /** Sunscreen is last because anything over it disturbs the film. */
  it('orders the phases the way products go on', () => {
    expect(PHASE_ORDER[0]).toBe('cleanse');
    expect(PHASE_ORDER.at(-1)).toBe('protect');
    expect(PHASE_ORDER.indexOf('treat')).toBeLessThan(PHASE_ORDER.indexOf('moisturise'));
  });
});
