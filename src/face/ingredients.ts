/**
 * The ingredient catalogue.
 *
 * This app recommends ingredients and product categories, never brands. That is
 * not squeamishness about commerce — it is that a brand recommendation from
 * something that has never seen the product, the formulation or the price is
 * fabrication, and a formula's concentration, pH and vehicle matter more than
 * its name. "A fragrance-free gel cleanser with 2% salicylic acid" is a thing
 * you can walk into a shop and buy, and it is a claim this app can actually
 * stand behind.
 *
 * Every entry carries the INCI names to look for on a label, since that is what
 * is printed on the back of the bottle, and an evidence tier, because the gap
 * between "decades of trials" and "one promising in-vitro paper" is the most
 * useful thing anyone can tell you about a skincare ingredient and it is
 * exactly what marketing removes.
 *
 * Two things this file is careful about:
 *
 *   Conflicts are real ones. Layering a retinoid over an acid on the same night
 *   is a genuine irritation problem. Vitamin C and niacinamide "cancelling out"
 *   is not — it comes from a 1960s stability experiment at temperatures no face
 *   reaches, and the catalogue says so rather than repeating it.
 *
 *   Contraindications are conservative. Anything with a pregnancy question mark
 *   is flagged, and the app declines to reason about it: it says to ask a
 *   clinician, because that is the correct answer and not a hedge.
 */

import type { SignId } from './signs';

export type IngredientId =
  | 'salicylicAcid'
  | 'benzoylPeroxide'
  | 'adapalene'
  | 'azelaicAcid'
  | 'niacinamide'
  | 'retinol'
  | 'retinaldehyde'
  | 'bakuchiol'
  | 'ascorbicAcid'
  | 'ascorbylGlucoside'
  | 'alphaArbutin'
  | 'tranexamicAcid'
  | 'glycolicAcid'
  | 'lacticAcid'
  | 'mandelicAcid'
  | 'ureaTen'
  | 'ceramides'
  | 'hyaluronicAcid'
  | 'glycerin'
  | 'panthenol'
  | 'squalane'
  | 'petrolatum'
  | 'dimethicone'
  | 'colloidalOatmeal'
  | 'centella'
  | 'allantoin'
  | 'zincOxide'
  | 'caffeine'
  | 'peptides'
  | 'sulfur'
  | 'clay'
  | 'mineralSunscreen'
  | 'organicSunscreen'
  | 'gentleCleanser'
  | 'gelCleanser';

export type IngredientPhase =
  | 'cleanse'
  | 'treat'
  | 'hydrate'
  | 'moisturise'
  | 'protect'
  | 'targeted';

export type TimeOfDay = 'am' | 'pm' | 'either';

export type EvidenceTier = 'strong' | 'moderate' | 'limited';

/**
 * Ingredients that do the same job by the same mechanism.
 *
 * Two members of a family in one routine is always a mistake, and it is not one
 * that comparing their treatment profiles reliably catches: retinol and
 * adapalene overlap on less than half of what they treat — adapalene leans
 * towards breakouts, retinol towards line structure — so a similarity threshold
 * loose enough to catch them catches things that genuinely belong together.
 * Naming the family is the honest way to say it.
 */
export type IngredientFamily = 'retinoid' | 'aha' | 'bha' | 'vitaminC' | 'brightener';

export interface Ingredient {
  readonly id: IngredientId;
  readonly name: string;
  /** What is actually printed on the back of the bottle. */
  readonly inci: readonly string[];
  readonly phase: IngredientPhase;
  readonly timeOfDay: TimeOfDay;
  /** Never recommend two from the same family at once. */
  readonly family?: IngredientFamily;
  /**
   * How strongly this addresses each sign, 0..1. Multiplied by the measured
   * severity to rank candidates, so an ingredient that is excellent for a
   * problem the user does not have never gets recommended.
   */
  readonly treats: Partial<Record<SignId, number>>;
  readonly evidence: EvidenceTier;
  /** 0 = inert, 3 = expect a reaction on the first week. */
  readonly irritancy: number;
  /** Weeks to build up to daily use. 0 means start as directed. */
  readonly rampWeeks: number;
  /** What to look for, in one sentence. */
  readonly look: string;
  /** How to use it, in one sentence. */
  readonly use: string;
  /** Ingredients that should not go on at the same time. */
  readonly conflicts: readonly IngredientId[];
  /** True when this is unsuitable for a compromised barrier. */
  readonly avoidOnDamagedBarrier?: boolean;
  /** True when pregnancy or breastfeeding needs a clinician's answer. */
  readonly pregnancyQuery?: boolean;
  /** Only offered when the user says they tolerate strong actives. */
  readonly experiencedOnly?: boolean;
  readonly note?: string;
}

export const INGREDIENTS: Record<IngredientId, Ingredient> = {
  gentleCleanser: {
    id: 'gentleCleanser',
    name: 'Non-foaming gentle cleanser',
    inci: ['Cetearyl alcohol', 'Coco-glucoside', 'Glycerin'],
    phase: 'cleanse',
    timeOfDay: 'either',
    treats: { dryness: 0.4, sensitivity: 0.5, redness: 0.3, dehydration: 0.3 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'A cream or milk texture, fragrance-free, that does not foam much.',
    use: 'Lukewarm water, thirty seconds, and stop before the skin feels tight.',
    conflicts: [],
    note: 'The most reliable improvement available to most reactive skin is a milder cleanser.',
  },
  gelCleanser: {
    id: 'gelCleanser',
    name: 'Gel cleanser',
    inci: ['Sodium cocoyl isethionate', 'Coco-betaine'],
    phase: 'cleanse',
    timeOfDay: 'either',
    treats: { oiliness: 0.5, breakouts: 0.3, pores: 0.2 },
    evidence: 'strong',
    irritancy: 1,
    rampWeeks: 0,
    look: 'A clear gel that rinses clean without a squeaky finish.',
    use: 'Morning and evening. If the skin feels tight by the second wash, use water alone in the morning.',
    conflicts: [],
  },
  salicylicAcid: {
    id: 'salicylicAcid',
    name: 'Salicylic acid (BHA)',
    inci: ['Salicylic acid', 'Betaine salicylate'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'bha',
    treats: { breakouts: 0.8, pores: 0.7, oiliness: 0.5, unevenTone: 0.2 },
    evidence: 'strong',
    irritancy: 1,
    rampWeeks: 2,
    look: '2% in a leave-on liquid or gel. Higher is not better on the face.',
    use: 'Start twice a week on dry skin, build to every other night.',
    conflicts: [
      'glycolicAcid',
      'lacticAcid',
      'mandelicAcid',
      'retinol',
      'retinaldehyde',
      'adapalene',
    ],
    avoidOnDamagedBarrier: true,
    note: 'Oil-soluble, so it works inside the pore rather than only on the surface — which is why it beats a glycolic acid for blackheads.',
  },
  benzoylPeroxide: {
    id: 'benzoylPeroxide',
    name: 'Benzoyl peroxide',
    inci: ['Benzoyl peroxide'],
    phase: 'targeted',
    timeOfDay: 'pm',
    treats: { breakouts: 0.9, oiliness: 0.2 },
    evidence: 'strong',
    irritancy: 2,
    rampWeeks: 3,
    look: '2.5% wash or gel. The 10% versions irritate far more and work no better.',
    use: 'On the affected area only, and give it five minutes before anything goes over it.',
    conflicts: ['retinol', 'retinaldehyde', 'ascorbicAcid'],
    avoidOnDamagedBarrier: true,
    note: 'Bleaches fabric — use white towels and an old pillowcase. It degrades tretinoin, though adapalene is stable alongside it.',
  },
  adapalene: {
    id: 'adapalene',
    name: 'Adapalene 0.1%',
    inci: ['Adapalene'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'retinoid',
    treats: { breakouts: 0.85, pores: 0.5, unevenTone: 0.4, foreheadLines: 0.3, crowsFeet: 0.2 },
    evidence: 'strong',
    irritancy: 2,
    rampWeeks: 6,
    look: 'A 0.1% gel, sold without prescription in most places.',
    use: 'A pea-sized amount for the whole face, on dry skin, twice a week to start.',
    conflicts: ['salicylicAcid', 'glycolicAcid', 'lacticAcid', 'mandelicAcid'],
    pregnancyQuery: true,
    note: 'Expect it to get worse around weeks two to six before it gets better. Stopping there is the most common way people miss the benefit.',
  },
  azelaicAcid: {
    id: 'azelaicAcid',
    name: 'Azelaic acid',
    inci: ['Azelaic acid'],
    phase: 'treat',
    timeOfDay: 'either',
    treats: { redness: 0.7, unevenTone: 0.6, breakouts: 0.5, sensitivity: 0.3 },
    evidence: 'strong',
    irritancy: 1,
    rampWeeks: 2,
    look: '10% over the counter; 15–20% is prescription in most places.',
    use: 'A thin layer, morning or evening. It can sting for the first minute.',
    conflicts: [],
    note: 'Unusually good value here: it is one of very few actives that addresses redness, marks and breakouts at once, and it is tolerated by most reactive skin.',
  },
  niacinamide: {
    id: 'niacinamide',
    name: 'Niacinamide',
    inci: ['Niacinamide'],
    phase: 'treat',
    timeOfDay: 'either',
    treats: {
      oiliness: 0.5,
      pores: 0.4,
      unevenTone: 0.5,
      redness: 0.4,
      sensitivity: 0.4,
      dehydration: 0.3,
    },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: '4–5%. The 10% versions are more likely to sting and no more effective.',
    use: 'Either time of day, under moisturiser.',
    conflicts: [],
    note: 'It does not "cancel out" vitamin C. That claim comes from a stability experiment at temperatures a face never reaches.',
  },
  retinol: {
    id: 'retinol',
    name: 'Retinol',
    inci: ['Retinol', 'Retinyl propionate'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'retinoid',
    treats: {
      foreheadLines: 0.7,
      crowsFeet: 0.7,
      smileLines: 0.4,
      unevenTone: 0.5,
      pores: 0.4,
      firmness: 0.4,
      breakouts: 0.4,
    },
    evidence: 'strong',
    irritancy: 2,
    rampWeeks: 8,
    look: '0.3% to start, 0.5–1% once established. In an opaque, airless container.',
    use: 'Pea-sized, on dry skin, two nights a week, rising by one night every fortnight.',
    conflicts: ['salicylicAcid', 'glycolicAcid', 'lacticAcid', 'mandelicAcid', 'benzoylPeroxide'],
    avoidOnDamagedBarrier: true,
    pregnancyQuery: true,
    note: 'The best-evidenced ingredient for line structure. It is also the one most often abandoned in week three — the ramp exists for a reason.',
  },
  retinaldehyde: {
    id: 'retinaldehyde',
    name: 'Retinaldehyde',
    inci: ['Retinal', 'Retinaldehyde'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'retinoid',
    treats: { foreheadLines: 0.7, crowsFeet: 0.7, unevenTone: 0.5, breakouts: 0.5, firmness: 0.4 },
    evidence: 'moderate',
    irritancy: 2,
    rampWeeks: 6,
    look: '0.05–0.1%.',
    use: 'As retinol, but it tends to show results sooner.',
    conflicts: ['salicylicAcid', 'glycolicAcid', 'lacticAcid', 'benzoylPeroxide'],
    avoidOnDamagedBarrier: true,
    pregnancyQuery: true,
    note: 'One conversion step closer to retinoic acid than retinol, so it acts faster at similar tolerability.',
  },
  bakuchiol: {
    id: 'bakuchiol',
    name: 'Bakuchiol',
    inci: ['Bakuchiol'],
    phase: 'treat',
    timeOfDay: 'either',
    family: 'retinoid',
    treats: { foreheadLines: 0.35, crowsFeet: 0.35, unevenTone: 0.3, firmness: 0.2 },
    evidence: 'limited',
    irritancy: 0,
    rampWeeks: 0,
    look: '0.5–1%.',
    use: 'Either time of day. No ramp needed.',
    conflicts: [],
    note: 'Offered only where a retinoid is ruled out. The evidence is a handful of small trials, not the decades behind retinoids, and it is weaker.',
  },
  ascorbicAcid: {
    id: 'ascorbicAcid',
    name: 'L-ascorbic acid (vitamin C)',
    inci: ['Ascorbic acid'],
    phase: 'treat',
    timeOfDay: 'am',
    family: 'vitaminC',
    treats: { unevenTone: 0.6, darkCircles: 0.2, firmness: 0.3, foreheadLines: 0.2 },
    evidence: 'strong',
    irritancy: 1,
    rampWeeks: 2,
    look: '10–20% at a low pH, in an opaque airless bottle. If it has turned orange, it is finished.',
    use: 'Mornings, before moisturiser and sunscreen.',
    conflicts: ['benzoylPeroxide'],
    note: 'Unstable by nature. A cheap bottle used within three months beats an expensive one left open for a year.',
  },
  ascorbylGlucoside: {
    id: 'ascorbylGlucoside',
    name: 'Stable vitamin C derivative',
    inci: ['Ascorbyl glucoside', 'Sodium ascorbyl phosphate', 'Tetrahexyldecyl ascorbate'],
    phase: 'treat',
    timeOfDay: 'am',
    family: 'vitaminC',
    treats: { unevenTone: 0.35, firmness: 0.15 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Any of the derivative names above.',
    use: 'Mornings. Gentler, and it keeps.',
    conflicts: [],
    note: 'Weaker than L-ascorbic acid, and far less fussy. The right trade for reactive skin.',
  },
  alphaArbutin: {
    id: 'alphaArbutin',
    name: 'Alpha arbutin',
    inci: ['Alpha-arbutin'],
    phase: 'treat',
    timeOfDay: 'either',
    family: 'brightener',
    treats: { unevenTone: 0.5 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: '2%.',
    use: 'Either time of day, on the marked areas or all over.',
    conflicts: [],
  },
  tranexamicAcid: {
    id: 'tranexamicAcid',
    name: 'Tranexamic acid',
    inci: ['Tranexamic acid'],
    phase: 'treat',
    timeOfDay: 'either',
    family: 'brightener',
    treats: { unevenTone: 0.5, redness: 0.3 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: '2–5%.',
    use: 'Either time of day. Works slowly — give it twelve weeks.',
    conflicts: [],
  },
  glycolicAcid: {
    id: 'glycolicAcid',
    name: 'Glycolic acid (AHA)',
    inci: ['Glycolic acid'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'aha',
    treats: { unevenTone: 0.6, dryness: 0.4, foreheadLines: 0.3, pores: 0.3 },
    evidence: 'strong',
    irritancy: 2,
    rampWeeks: 4,
    look: '5–10% leave-on.',
    use: 'Two nights a week at most, never on the same night as a retinoid.',
    conflicts: [
      'retinol',
      'retinaldehyde',
      'adapalene',
      'salicylicAcid',
      'lacticAcid',
      'mandelicAcid',
    ],
    avoidOnDamagedBarrier: true,
    experiencedOnly: true,
    note: 'The smallest AHA molecule, so it penetrates fastest and irritates most. Lactic acid does most of the same work more gently.',
  },
  lacticAcid: {
    id: 'lacticAcid',
    name: 'Lactic acid (AHA)',
    inci: ['Lactic acid'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'aha',
    treats: { dryness: 0.5, unevenTone: 0.45, dehydration: 0.3, foreheadLines: 0.2 },
    evidence: 'strong',
    irritancy: 1,
    rampWeeks: 3,
    look: '5–10%.',
    use: 'Twice a week, evenings, on nights without a retinoid.',
    conflicts: ['retinol', 'retinaldehyde', 'adapalene', 'salicylicAcid', 'glycolicAcid'],
    avoidOnDamagedBarrier: true,
    note: 'A humectant as well as an exfoliant, which is why it suits dry skin better than glycolic does.',
  },
  mandelicAcid: {
    id: 'mandelicAcid',
    name: 'Mandelic acid (AHA)',
    inci: ['Mandelic acid'],
    phase: 'treat',
    timeOfDay: 'pm',
    family: 'aha',
    treats: { unevenTone: 0.4, breakouts: 0.35, dryness: 0.25 },
    evidence: 'moderate',
    irritancy: 1,
    rampWeeks: 2,
    look: '5–10%.',
    use: 'Twice a week, evenings.',
    conflicts: [
      'retinol',
      'retinaldehyde',
      'adapalene',
      'salicylicAcid',
      'glycolicAcid',
      'lacticAcid',
    ],
    note: 'The largest common AHA, so the slowest and gentlest. Often the right first acid on richer skin tones, where irritation turns into pigment.',
  },
  ureaTen: {
    id: 'ureaTen',
    name: 'Urea 10%',
    inci: ['Urea'],
    phase: 'moisturise',
    timeOfDay: 'pm',
    treats: { dryness: 0.7, dehydration: 0.4 },
    evidence: 'strong',
    irritancy: 1,
    rampWeeks: 0,
    look: '5–10% in a cream. Above 10% is for hands and feet.',
    use: 'Evenings, on genuinely flaking areas.',
    conflicts: [],
    note: 'Both a humectant and a mild keratolytic — it holds water and loosens the scale at the same time.',
  },
  ceramides: {
    id: 'ceramides',
    name: 'Ceramides',
    inci: ['Ceramide NP', 'Ceramide AP', 'Ceramide EOP'],
    phase: 'moisturise',
    timeOfDay: 'either',
    treats: { dryness: 0.7, sensitivity: 0.6, redness: 0.3, dehydration: 0.4 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Ceramides with cholesterol and a fatty acid — the three-part blend, not ceramides alone.',
    use: 'Morning and evening, as the moisturiser step.',
    conflicts: [],
    note: 'These are the lipids the barrier is actually made of. For a damaged barrier this is the treatment, not the supporting act.',
  },
  hyaluronicAcid: {
    id: 'hyaluronicAcid',
    name: 'Hyaluronic acid',
    inci: ['Sodium hyaluronate', 'Hyaluronic acid'],
    phase: 'hydrate',
    timeOfDay: 'either',
    treats: { dehydration: 0.6, dryness: 0.3 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Any concentration. More is not better.',
    use: 'On damp skin, and always with a moisturiser over it.',
    conflicts: [],
    note: 'It is a humectant: in dry air, with nothing sealing it, it can pull water out of the skin instead of into it. The moisturiser over the top is not optional.',
  },
  glycerin: {
    id: 'glycerin',
    name: 'Glycerin',
    inci: ['Glycerin'],
    phase: 'hydrate',
    timeOfDay: 'either',
    treats: { dehydration: 0.55, dryness: 0.4, sensitivity: 0.2 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'High in the ingredient list — often in the first five.',
    use: 'Already in most decent moisturisers. Worth checking for rather than buying separately.',
    conflicts: [],
    note: 'Cheaper than hyaluronic acid, better evidenced, and in nearly everything already.',
  },
  panthenol: {
    id: 'panthenol',
    name: 'Panthenol',
    inci: ['Panthenol', 'Provitamin B5'],
    phase: 'hydrate',
    timeOfDay: 'either',
    treats: { sensitivity: 0.45, redness: 0.35, dryness: 0.35, dehydration: 0.3 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: '2–5%.',
    use: 'Either time of day. Particularly useful while ramping up an active.',
    conflicts: [],
  },
  squalane: {
    id: 'squalane',
    name: 'Squalane',
    inci: ['Squalane'],
    phase: 'moisturise',
    timeOfDay: 'either',
    treats: { dryness: 0.5, dehydration: 0.3, sensitivity: 0.2 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Olive- or sugarcane-derived. A single-ingredient oil.',
    use: 'A few drops as the last step, or mixed into moisturiser.',
    conflicts: [],
    note: 'Light enough that most oily skin tolerates it, which is unusual for an oil.',
  },
  petrolatum: {
    id: 'petrolatum',
    name: 'Petrolatum',
    inci: ['Petrolatum'],
    phase: 'moisturise',
    timeOfDay: 'pm',
    treats: { dryness: 0.8, sensitivity: 0.4, dehydration: 0.4 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Plain white petroleum jelly.',
    use: 'A thin layer over moisturiser at night, on dry patches.',
    conflicts: [],
    note: 'The most effective occlusive there is, and among the cheapest. Not for anyone whose breakouts sit where they put it.',
  },
  dimethicone: {
    id: 'dimethicone',
    name: 'Dimethicone',
    inci: ['Dimethicone'],
    phase: 'moisturise',
    timeOfDay: 'either',
    treats: { dryness: 0.45, sensitivity: 0.3, redness: 0.2 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'High in the list of a light lotion.',
    use: 'Either time of day.',
    conflicts: [],
    note: 'Seals water in without the heaviness of petrolatum, and does not clog for most people despite what the internet says.',
  },
  colloidalOatmeal: {
    id: 'colloidalOatmeal',
    name: 'Colloidal oatmeal',
    inci: ['Avena sativa (oat) kernel flour', 'Colloidal oatmeal'],
    phase: 'moisturise',
    timeOfDay: 'either',
    treats: { sensitivity: 0.6, redness: 0.45, dryness: 0.3 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Listed as colloidal oatmeal, usually near the top.',
    use: 'As the moisturiser, during a flare.',
    conflicts: [],
  },
  centella: {
    id: 'centella',
    name: 'Centella asiatica',
    inci: ['Centella asiatica extract', 'Madecassoside', 'Asiaticoside'],
    phase: 'hydrate',
    timeOfDay: 'either',
    treats: { sensitivity: 0.5, redness: 0.45 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: 'Madecassoside or asiaticoside named specifically, rather than just "cica".',
    use: 'Either time of day, under moisturiser.',
    conflicts: [],
  },
  allantoin: {
    id: 'allantoin',
    name: 'Allantoin',
    inci: ['Allantoin'],
    phase: 'hydrate',
    timeOfDay: 'either',
    treats: { sensitivity: 0.35, redness: 0.25, dryness: 0.2 },
    evidence: 'moderate',
    irritancy: 0,
    rampWeeks: 0,
    look: '0.5–2%, usually alongside other soothing ingredients.',
    use: 'Either time of day.',
    conflicts: [],
  },
  zincOxide: {
    id: 'zincOxide',
    name: 'Zinc oxide',
    inci: ['Zinc oxide'],
    phase: 'protect',
    timeOfDay: 'am',
    treats: { redness: 0.3, sensitivity: 0.3, unevenTone: 0.4 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'A mineral sunscreen with zinc oxide as the main filter.',
    use: 'Every morning, and it is the last step.',
    conflicts: [],
  },
  caffeine: {
    id: 'caffeine',
    name: 'Caffeine',
    inci: ['Caffeine'],
    phase: 'targeted',
    timeOfDay: 'am',
    treats: { eyeBags: 0.35, darkCircles: 0.25 },
    evidence: 'limited',
    irritancy: 0,
    rampWeeks: 0,
    look: '3–5% in an eye product.',
    use: 'Mornings, patted around the orbital bone — not on the lid.',
    conflicts: [],
    note: 'A temporary vasoconstrictor. It reduces puffiness for a few hours and does nothing structural, and the app will not pretend otherwise.',
  },
  peptides: {
    id: 'peptides',
    name: 'Peptides',
    inci: ['Palmitoyl tripeptide-1', 'Palmitoyl tetrapeptide-7', 'Acetyl hexapeptide-8'],
    phase: 'treat',
    timeOfDay: 'either',
    treats: { firmness: 0.25, foreheadLines: 0.2, crowsFeet: 0.2 },
    evidence: 'limited',
    irritancy: 0,
    rampWeeks: 0,
    look: 'A named peptide rather than "peptide complex".',
    use: 'Either time of day.',
    conflicts: [],
    note: 'Evidence is thin and mostly manufacturer-run. Harmless, and not where the money should go first.',
  },
  sulfur: {
    id: 'sulfur',
    name: 'Sulfur',
    inci: ['Sulfur', 'Colloidal sulfur'],
    phase: 'targeted',
    timeOfDay: 'pm',
    treats: { breakouts: 0.5, oiliness: 0.35, redness: 0.2 },
    evidence: 'moderate',
    irritancy: 1,
    rampWeeks: 1,
    look: '3–10% as a spot treatment or mask.',
    use: 'On individual spots overnight.',
    conflicts: [],
    note: 'Smells of it. Tolerated by many people who cannot use benzoyl peroxide.',
  },
  clay: {
    id: 'clay',
    name: 'Clay mask',
    inci: ['Kaolin', 'Bentonite'],
    phase: 'targeted',
    timeOfDay: 'pm',
    treats: { oiliness: 0.4, pores: 0.3 },
    evidence: 'limited',
    irritancy: 1,
    rampWeeks: 0,
    look: 'Kaolin for a gentler mask, bentonite for a stronger one.',
    use: 'Once a week on the T-zone only, and rinse before it cracks.',
    conflicts: [],
    avoidOnDamagedBarrier: true,
    note: 'The effect lasts hours, not days. Useful before an event, not a treatment.',
  },
  mineralSunscreen: {
    id: 'mineralSunscreen',
    name: 'Mineral sunscreen SPF 30+',
    inci: ['Zinc oxide', 'Titanium dioxide'],
    phase: 'protect',
    timeOfDay: 'am',
    treats: { unevenTone: 0.7, foreheadLines: 0.4, crowsFeet: 0.4, firmness: 0.35, redness: 0.3 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'SPF 30 or higher, broad spectrum. Tinted versions avoid the white cast.',
    use: 'Every morning, generously, and again if you are out all day.',
    conflicts: [],
    note: 'On pigmenting skin this is the single highest-value product in the routine. Visible light drives melasma, and a tinted mineral filter blocks some of it where a clear one does not.',
  },
  organicSunscreen: {
    id: 'organicSunscreen',
    name: 'Sunscreen SPF 30+',
    inci: ['Avobenzone', 'Octocrylene', 'Tinosorb', 'Uvinul'],
    phase: 'protect',
    timeOfDay: 'am',
    treats: { unevenTone: 0.7, foreheadLines: 0.4, crowsFeet: 0.4, firmness: 0.35 },
    evidence: 'strong',
    irritancy: 0,
    rampWeeks: 0,
    look: 'SPF 30 or higher, broad spectrum, in a texture you will actually wear daily.',
    use: 'Every morning, as the last step before makeup.',
    conflicts: [],
    note: 'The one you will wear every day beats the one you will not. That is the entire selection criterion.',
  },
};

export const INGREDIENT_IDS = Object.keys(INGREDIENTS) as IngredientId[];

export const EVIDENCE_LABEL: Record<EvidenceTier, string> = {
  strong: 'Well established',
  moderate: 'Reasonable evidence',
  limited: 'Thin evidence',
};

export const EVIDENCE_NOTE: Record<EvidenceTier, string> = {
  strong: 'Repeatedly shown to work in controlled trials.',
  moderate: 'Supported, but by fewer or smaller studies.',
  limited: 'Mostly in-vitro or manufacturer-run work. Treat claims carefully.',
};

export const PHASE_LABEL: Record<IngredientPhase, string> = {
  cleanse: 'Cleanse',
  treat: 'Treat',
  hydrate: 'Hydrate',
  moisturise: 'Moisturise',
  protect: 'Protect',
  targeted: 'Spot treat',
};

/**
 * The order products go on, and why it is this order.
 *
 * Thinnest to thickest is the usual rule and it is roughly right, but the real
 * constraint is that a leave-on active has to reach skin rather than sit on top
 * of an occlusive. Sunscreen is last because anything applied over it disturbs
 * the film it depends on.
 */
export const PHASE_ORDER: readonly IngredientPhase[] = [
  'cleanse',
  'treat',
  'hydrate',
  'moisturise',
  'targeted',
  'protect',
];

/** True when both belong to the same family, so only one of them belongs in a routine. */
export function sameFamily(a: IngredientId, b: IngredientId): boolean {
  const first = INGREDIENTS[a].family;
  return first !== undefined && first === INGREDIENTS[b].family;
}

/** True when the two ingredients should not be applied in the same session. */
export function conflicts(a: IngredientId, b: IngredientId): boolean {
  return INGREDIENTS[a].conflicts.includes(b) || INGREDIENTS[b].conflicts.includes(a);
}

/** Every ingredient that meaningfully addresses a sign, best first. */
export function forSign(sign: SignId): Ingredient[] {
  return INGREDIENT_IDS.map((id) => INGREDIENTS[id])
    .filter((ingredient) => (ingredient.treats[sign] ?? 0) >= 0.3)
    .sort((a, b) => (b.treats[sign] ?? 0) - (a.treats[sign] ?? 0));
}
