/**
 * The linear algebra the classifier needs, and nothing else.
 *
 * Dense, row-major, Float64Array. A matrix library would be a dependency, and
 * the largest thing multiplied here is 56x8 — the whole forward pass is under a
 * microsecond, so there is nothing to gain from one and a supply chain to lose.
 */

export interface Matrix {
  readonly rows: number;
  readonly cols: number;
  readonly data: Float64Array;
}

export function zeros(rows: number, cols: number): Matrix {
  return { rows, cols, data: new Float64Array(rows * cols) };
}

export function matrixFrom(rows: number, cols: number, values: readonly number[]): Matrix {
  if (values.length !== rows * cols) {
    throw new Error(`matrixFrom: expected ${rows * cols} values, got ${values.length}`);
  }
  return { rows, cols, data: Float64Array.from(values) };
}

export function cloneMatrix(matrix: Matrix): Matrix {
  return { rows: matrix.rows, cols: matrix.cols, data: Float64Array.from(matrix.data) };
}

export function at(matrix: Matrix, row: number, col: number): number {
  return matrix.data[row * matrix.cols + col] ?? 0;
}

export function setAt(matrix: Matrix, row: number, col: number, value: number): void {
  matrix.data[row * matrix.cols + col] = value;
}

/** y = W x + b, where W is (out x in). */
export function affine(
  weights: Matrix,
  bias: Float64Array,
  input: readonly number[],
): Float64Array {
  const out = new Float64Array(weights.rows);
  for (let row = 0; row < weights.rows; row += 1) {
    let sum = bias[row] ?? 0;
    const offset = row * weights.cols;
    for (let col = 0; col < weights.cols; col += 1) {
      sum += (weights.data[offset + col] ?? 0) * (input[col] ?? 0);
    }
    out[row] = sum;
  }
  return out;
}

/**
 * Softmax with the max subtracted first. Without that shift a logit of 800 —
 * which a diverging training run will produce — overflows to Infinity and the
 * whole vector becomes NaN, silently.
 */
export function softmax(logits: Float64Array | readonly number[]): number[] {
  let max = -Infinity;
  for (let i = 0; i < logits.length; i += 1) {
    const value = logits[i] ?? 0;
    if (value > max) max = value;
  }
  const exponentials: number[] = [];
  let total = 0;
  for (let i = 0; i < logits.length; i += 1) {
    const value = Math.exp((logits[i] ?? 0) - max);
    exponentials.push(value);
    total += value;
  }
  if (total === 0) return exponentials.map(() => 1 / exponentials.length);
  return exponentials.map((value) => value / total);
}

export function tanh(values: Float64Array): Float64Array {
  const out = new Float64Array(values.length);
  for (let i = 0; i < values.length; i += 1) out[i] = Math.tanh(values[i] ?? 0);
  return out;
}

/** d/dx tanh(x) expressed through the already-computed output. */
export function tanhGradient(activations: Float64Array): Float64Array {
  const out = new Float64Array(activations.length);
  for (let i = 0; i < activations.length; i += 1) {
    const a = activations[i] ?? 0;
    out[i] = 1 - a * a;
  }
  return out;
}

export function argmax(values: readonly number[]): number {
  let best = 0;
  let bestValue = -Infinity;
  for (const [index, value] of values.entries()) {
    if (value > bestValue) {
      bestValue = value;
      best = index;
    }
  }
  return best;
}

/**
 * Shannon entropy of a distribution, normalised so 1 means "no idea at all".
 * The classifier abstains on this rather than on the top probability, because
 * a 0.45/0.44/0.11 split and a 0.45/0.30/0.25 split have the same top value and
 * very different meanings.
 */
export function normalisedEntropy(probabilities: readonly number[]): number {
  if (probabilities.length <= 1) return 0;
  let entropy = 0;
  for (const p of probabilities) {
    if (p > 0) entropy -= p * Math.log(p);
  }
  return entropy / Math.log(probabilities.length);
}

export function dot(a: readonly number[], b: readonly number[]): number {
  let sum = 0;
  for (let i = 0; i < a.length; i += 1) sum += (a[i] ?? 0) * (b[i] ?? 0);
  return sum;
}

/** Sum of squares of every weight — the L2 term, added to the loss. */
export function frobeniusSquared(matrix: Matrix): number {
  let sum = 0;
  for (let i = 0; i < matrix.data.length; i += 1) {
    const value = matrix.data[i] ?? 0;
    sum += value * value;
  }
  return sum;
}

/**
 * Adam, one slot per parameter tensor.
 *
 * Plain SGD needs its learning rate tuned per feature here, because the
 * features have very different variances — landmark confidence barely moves
 * while shine ratio uses its whole range. Adam's per-parameter scaling removes
 * that tuning, which matters because this trainer is meant to be re-run by
 * someone with their own labels and no appetite for hyperparameter search.
 */
export class AdamState {
  private readonly firstMoment: Float64Array;
  private readonly secondMoment: Float64Array;
  private step = 0;

  constructor(
    size: number,
    private readonly learningRate = 0.05,
    private readonly beta1 = 0.9,
    private readonly beta2 = 0.999,
    private readonly epsilon = 1e-8,
  ) {
    this.firstMoment = new Float64Array(size);
    this.secondMoment = new Float64Array(size);
  }

  /** Applies one update in place and returns the parameters for chaining. */
  apply(parameters: Float64Array, gradients: Float64Array): Float64Array {
    this.step += 1;
    const correction1 = 1 - this.beta1 ** this.step;
    const correction2 = 1 - this.beta2 ** this.step;

    for (let i = 0; i < parameters.length; i += 1) {
      const gradient = gradients[i] ?? 0;
      const m = this.beta1 * (this.firstMoment[i] ?? 0) + (1 - this.beta1) * gradient;
      const v = this.beta2 * (this.secondMoment[i] ?? 0) + (1 - this.beta2) * gradient * gradient;
      this.firstMoment[i] = m;
      this.secondMoment[i] = v;
      const mHat = m / correction1;
      const vHat = v / correction2;
      parameters[i] =
        (parameters[i] ?? 0) - (this.learningRate * mHat) / (Math.sqrt(vHat) + this.epsilon);
    }
    return parameters;
  }
}
