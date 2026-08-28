import { describe, expect, it } from 'vitest';
import { parseGoal, sanitiseGoalText } from './parser';

/** A NUL and a BEL smuggled into typed input. */
const CONTROL_SAMPLE = 'bigger\u0000\u0007calves';

describe('the design brief sentence', () => {
  const plan = parseGoal(
    'I want bigger calves without increasing my waist, and I want to clear up my acne.',
  );

  it('finds exactly two goals, one per module', () => {
    expect(plan.goals.map((goal) => goal.module)).toEqual(['body', 'face']);
    expect(plan.understood).toBe(true);
  });

  it('reads the body goal as a ratio', () => {
    const body = plan.goals[0];
    expect(body?.headline).toBe('calfWaistIndex');
    expect(body?.title).toBe('Calves up, waist flat');
    expect(body?.metrics).toEqual(expect.arrayContaining(['calfLeft', 'calfRight', 'waist']));
  });

  it('holds the waist rather than promising to shrink it', () => {
    const waistTarget = plan.goals[0]?.targets.find((target) => target.metric === 'waist');
    expect(waistTarget?.direction).toBe('hold');
  });

  it('reads the skin goal as a severity score', () => {
    const face = plan.goals[1];
    expect(face?.headline).toBe('inflammationIndex');
    expect(face?.title).toBe('Clear acne');
    expect(face?.metrics).toEqual(
      expect.arrayContaining(['lesionCount', 'rednessIndex', 'pihCoverage']),
    );
  });

  it('summarises the plan the way the design does', () => {
    expect(plan.reply).toBe(
      "Two goals. One is a ratio, one is a severity score. Here's what I'll measure:",
    );
    expect(plan.frames).toBe(5);
    expect(plan.seconds).toBe(100);
  });
});

describe('direction resolution', () => {
  it('reads a plain increase', () => {
    const [goal] = parseGoal('I want to build bigger shoulders').goals;
    expect(goal?.targets[0]).toMatchObject({ metric: 'shoulder', direction: 'increase' });
  });

  it('reads a plain decrease', () => {
    const [goal] = parseGoal('I want to lose belly fat').goals;
    expect(goal?.targets[0]).toMatchObject({ metric: 'waist', direction: 'decrease' });
  });

  it('reads an explicit hold', () => {
    const [goal] = parseGoal('grow my calves and keep my waist the same').goals;
    const waist = goal?.targets.find((target) => target.metric === 'waist');
    expect(waist?.direction).toBe('hold');
  });

  it('treats every negation form as a hold', () => {
    for (const sentence of [
      'bigger calves without a bigger waist',
      'bigger calves but not a bigger waist',
      'grow calves, avoid waist growth',
    ]) {
      const waist = parseGoal(sentence).goals[0]?.targets.find((t) => t.metric === 'waist');
      expect(waist?.direction, sentence).toBe('hold');
    }
  });

  it('knows that better texture means a higher number', () => {
    const [goal] = parseGoal('I want to improve my skin texture').goals;
    const texture = goal?.targets.find((target) => target.metric === 'textureUniformity');
    expect(texture?.direction).toBe('increase');
  });
});

describe('ratios', () => {
  it('promotes shoulder:waist when shoulders rise and the waist holds', () => {
    const [goal] = parseGoal('wider shoulders without gaining waist').goals;
    expect(goal?.headline).toBe('shoulderWaistIndex');
    expect(goal?.metrics).toEqual(expect.arrayContaining(['shoulder', 'waist']));
  });

  it('does not invent a ratio from a single part', () => {
    const [goal] = parseGoal('bigger calves').goals;
    expect(goal?.headline).toBe('calfLeft');
  });
});

describe('comparatives', () => {
  it('reads "under" as a ceiling and promotes the ratio', () => {
    const plan = parseGoal('wider shoulders, waist under 32 inches');
    const goal = plan.goals[0];
    expect(goal?.headline).toBe('shoulderWaistIndex');
    expect(goal?.targets.find((t) => t.metric === 'waist')?.direction).toBe('decrease');
    expect(goal?.targets.find((t) => t.metric === 'waist')?.value).toBeCloseTo(81.28, 2);
    expect(plan.reply).toContain("It's a ratio.");
  });

  it('reads "over" as a floor', () => {
    const goal = parseGoal('calves over 40 cm').goals[0];
    expect(goal?.targets[0]?.direction).toBe('increase');
    expect(goal?.targets[0]?.value).toBe(40);
  });

  it('calls a plain measurement a measurement, not a severity score', () => {
    expect(parseGoal('smaller waist').reply).toContain("It's a measurement.");
  });
});

describe('numeric targets', () => {
  it('reads centimetres', () => {
    const [goal] = parseGoal('get my calves to 40 cm').goals;
    expect(goal?.targets[0]?.value).toBe(40);
  });

  it('converts inches', () => {
    const [goal] = parseGoal('get my waist under 32 inches').goals;
    expect(goal?.targets[0]?.value).toBeCloseTo(81.28, 2);
  });
});

describe('vocabulary breadth', () => {
  it('maps skin synonyms onto the face module', () => {
    for (const sentence of [
      'clear up my breakouts',
      'fewer pimples',
      'calm my rosacea',
      'fade my dark spots',
    ]) {
      expect(parseGoal(sentence).goals[0]?.module, sentence).toBe('face');
    }
  });

  it('prefers the specific term over the general one', () => {
    const [goal] = parseGoal('my skin keeps breaking out with acne').goals;
    expect(goal?.title).toBe('Clear acne');
  });
});

describe('input it cannot use', () => {
  it('says so plainly rather than inventing a plan', () => {
    const plan = parseGoal('I want to be happier and more productive');
    expect(plan.understood).toBe(false);
    expect(plan.goals).toEqual([]);
    expect(plan.reply).toContain('could not find anything measurable');
  });

  it('handles an empty string', () => {
    expect(parseGoal('   ').understood).toBe(false);
  });
});

describe('sanitisation', () => {
  it('collapses whitespace', () => {
    expect(sanitiseGoalText('  bigger \n\n calves  ')).toBe('bigger calves');
  });

  it('strips control characters', () => {
    expect(sanitiseGoalText(CONTROL_SAMPLE)).toBe('bigger calves');
  });

  it('caps absurdly long input', () => {
    expect(sanitiseGoalText('a'.repeat(10_000))).toHaveLength(400);
  });

  it('is deterministic', () => {
    const sentence = 'bigger calves without increasing my waist, and clear up my acne';
    expect(parseGoal(sentence)).toEqual(parseGoal(sentence));
  });
});
