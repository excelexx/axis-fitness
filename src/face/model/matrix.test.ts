import { describe, expect, it } from 'vitest';
import {
  AdamState,
  affine,
  argmax,
  cloneMatrix,
  dot,
  frobeniusSquared,
  matrixFrom,
  normalisedEntropy,
  softmax,
  tanh,
  tanhGradient,
  zeros,
} from './matrix';

describe('matrices', () => {
  it('rejects the wrong number of values', () => {
    expect(() => matrixFrom(2, 2, [1, 2, 3])).toThrow();
  });

  it('copies rather than aliasing', () => {
    const original = matrixFrom(1, 2, [1, 2]);
    const copy = cloneMatrix(original);
    copy.data[0] = 99;
    expect(original.data[0]).toBe(1);
  });

  it('computes Wx + b', () => {
    const weights = matrixFrom(2, 3, [1, 0, 0, 0, 1, 1]);
    const out = affine(weights, Float64Array.from([10, 20]), [1, 2, 3]);
    expect(Array.from(out)).toEqual([11, 25]);
  });

  it('starts at zero', () => {
    expect(frobeniusSquared(zeros(3, 3))).toBe(0);
  });

  it('sums squares for the L2 term', () => {
    expect(frobeniusSquared(matrixFrom(1, 3, [1, 2, 3]))).toBe(14);
  });

  it('dots two vectors', () => {
    expect(dot([1, 2, 3], [4, 5, 6])).toBe(32);
  });
});

describe('softmax', () => {
  it('produces a distribution', () => {
    const p = softmax([1, 2, 3]);
    expect(p.reduce((sum, value) => sum + value, 0)).toBeCloseTo(1, 10);
    expect(Math.min(...p)).toBeGreaterThan(0);
  });

  it('is uniform for equal logits', () => {
    for (const value of softmax([5, 5, 5, 5])) expect(value).toBeCloseTo(0.25, 10);
  });

  /**
   * Without subtracting the max first, a logit a training run can genuinely
   * reach overflows to Infinity and the whole vector silently becomes NaN.
   */
  it('survives logits large enough to overflow a naive implementation', () => {
    const p = softmax([800, 799, 1]);
    expect(p.every((value) => Number.isFinite(value))).toBe(true);
    expect(p[0] ?? 0).toBeGreaterThan(0.6);
  });

  it('is invariant to a constant shift', () => {
    const a = softmax([1, 2, 3]);
    const b = softmax([101, 102, 103]);
    for (const [index, value] of a.entries()) expect(value).toBeCloseTo(b[index] ?? 0, 10);
  });
});

describe('entropy', () => {
  it('is one for a uniform distribution and zero for a certain one', () => {
    expect(normalisedEntropy([0.25, 0.25, 0.25, 0.25])).toBeCloseTo(1, 6);
    expect(normalisedEntropy([1, 0, 0, 0])).toBeCloseTo(0, 6);
  });

  /**
   * The reason abstention is judged on entropy rather than on the top
   * probability: these two have the same winner, and only one of them is a
   * genuine three-way tie.
   */
  it('distinguishes a two-way tie from a spread the top value hides', () => {
    const tie = normalisedEntropy([0.45, 0.44, 0.06, 0.05]);
    const spread = normalisedEntropy([0.45, 0.2, 0.2, 0.15]);
    expect(spread).toBeGreaterThan(tie);
  });

  it('is zero for a single class', () => {
    expect(normalisedEntropy([1])).toBe(0);
  });
});

describe('activations', () => {
  it('saturates tanh and flattens its gradient there', () => {
    const activations = tanh(Float64Array.from([-6, 0, 6]));
    expect(activations[0] ?? 0).toBeLessThan(-0.99);
    expect(activations[1] ?? 1).toBeCloseTo(0, 6);

    const gradient = tanhGradient(activations);
    expect(gradient[1] ?? 0).toBeCloseTo(1, 6);
    expect(gradient[0] ?? 1).toBeLessThan(0.01);
  });

  it('finds the largest entry', () => {
    expect(argmax([0.1, 0.7, 0.2])).toBe(1);
    expect(argmax([])).toBe(0);
  });
});

describe('Adam', () => {
  it('descends a quadratic to its minimum', () => {
    // f(x) = (x - 3)^2, so the gradient is 2(x - 3) and the minimum is at 3.
    const parameters = Float64Array.from([0]);
    const adam = new AdamState(1, 0.1);
    for (let step = 0; step < 400; step += 1) {
      adam.apply(parameters, Float64Array.from([2 * ((parameters[0] ?? 0) - 3)]));
    }
    expect(parameters[0] ?? 0).toBeCloseTo(3, 2);
  });

  /**
   * The reason Adam is here rather than plain SGD: the features have very
   * different scales, and a single learning rate that suits one starves the
   * other. Per-parameter scaling removes the tuning this trainer should not
   * need.
   */
  it('moves parameters with very different gradient scales at a similar rate', () => {
    const parameters = Float64Array.from([0, 0]);
    const adam = new AdamState(2, 0.05);
    for (let step = 0; step < 200; step += 1) {
      adam.apply(
        parameters,
        Float64Array.from([2 * ((parameters[0] ?? 0) - 1), 200 * ((parameters[1] ?? 0) - 1)]),
      );
    }
    expect(parameters[0] ?? 0).toBeCloseTo(1, 1);
    expect(parameters[1] ?? 0).toBeCloseTo(1, 1);
  });
});
