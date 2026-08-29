/**
 * The visual judge: given two photographs of the same region taken at
 * different times, say which way it moved.
 *
 * This is deliberately the only interface the rest of the app knows about.
 * Swapping Gemini for another provider — or for an on-device model later —
 * should mean writing one new file that satisfies `VisualJudge` and changing
 * one line where the judge is constructed.
 */

/** Which way the tracked thing moved. `unclear` is a real answer, not a failure. */
export type Direction = 'improved' | 'worse' | 'unchanged' | 'unclear';

/** How big the move was. Null when direction is `unchanged` or `unclear`. */
export type Magnitude = 'slight' | 'noticeable' | 'major';

export interface Verdict {
  readonly direction: Direction;
  readonly magnitude: Magnitude | null;
  /** 0–1. The model's own confidence, before we adjust it for confounds. */
  readonly confidence: number;
  /** What the model says it actually saw. Short phrases, shown to the user. */
  readonly evidence: readonly string[];
  /**
   * Differences between the two captures that could be mistaken for change —
   * lighting, angle, distance, expression. Surfaced rather than hidden: this
   * is the cheap defence against confidently reporting a phantom trend.
   */
  readonly confounds: readonly string[];
}

export interface CompareRequest {
  /** Base64 JPEG/PNG data URLs, or bare base64. The adapter normalises. */
  readonly baseline: string;
  readonly current: string;
  /** What the user called it: "left eye bag", "this scar", "right calf". */
  readonly target: string;
  /** Which direction the user considers good, if they said. */
  readonly goal?: 'increase' | 'decrease' | 'unspecified';
  /** Days between the two captures, when known. Helps calibrate plausibility. */
  readonly daysApart?: number;
}

export interface VisualJudge {
  /** Stable identifier recorded alongside every verdict, so results stay attributable. */
  readonly id: string;
  compare(request: CompareRequest): Promise<Verdict>;
}

export class JudgeError extends Error {
  override readonly cause?: unknown;
  constructor(message: string, cause?: unknown) {
    super(message);
    this.name = 'JudgeError';
    this.cause = cause;
  }
}

/** A provider declining to look at an image is different from a network failure. */
export class JudgeRefusedError extends JudgeError {
  constructor(message: string) {
    super(message);
    this.name = 'JudgeRefusedError';
  }
}
