import { describe, expect, it } from 'vitest';
import {
  describeStanding,
  describeTrend,
  headlineFor,
  scoreOf,
  summarise,
  weightOf,
} from './trend';
import type { FaceCheckIn } from './store';
import type { Verdict } from '../judge';

function verdict(direction: Verdict['direction'], magnitude: Verdict['magnitude'] = null): Verdict {
  return { direction, magnitude, confidence: 0.8, evidence: [], confounds: [] };
}

function series(...verdicts: (Verdict | null)[]): FaceCheckIn[] {
  return verdicts.map((value, index) => ({
    id: `c${String(index)}`,
    targetId: 't',
    seq: index,
    at: index * 86_400_000,
    blobId: `b${String(index)}`,
    metrics: null,
    verdict: value,
    judgeId: value ? 'test' : null,
    error: null,
  }));
}

describe('scoreOf', () => {
  it('excludes unclear rather than scoring it as no change', () => {
    // "We could not tell" must not be averaged in as if it were "nothing moved".
    expect(scoreOf(verdict('unclear'))).toBeNull();
    expect(scoreOf(verdict('unchanged'))).toBe(0);
  });

  it('signs by direction and scales by magnitude', () => {
    expect(scoreOf(verdict('improved', 'major'))).toBe(3);
    expect(scoreOf(verdict('worse', 'major'))).toBe(-3);
    expect(scoreOf(verdict('improved', 'slight'))).toBe(1);
  });
});

describe('summarise', () => {
  it('does not call a single slight verdict a trend', () => {
    const trend = summarise(series(null, verdict('improved', 'slight')));
    expect(trend.direction).toBe('flat');
  });

  it('reports a direction once the run is consistently strong', () => {
    const trend = summarise(
      series(null, verdict('improved', 'noticeable'), verdict('improved', 'noticeable')),
    );
    expect(trend.direction).toBe('better');
  });

  it('ignores the baseline and unjudged check-ins when counting', () => {
    const trend = summarise(series(null, verdict('improved', 'major'), null));
    expect(trend.n).toBe(1);
  });

  it('withholds a percentile until there is enough history to rank against', () => {
    expect(summarise(series(null, verdict('improved', 'slight'))).percentile).toBeNull();
    const enough = summarise(
      series(null, verdict('worse', 'slight'), verdict('unchanged'), verdict('improved', 'major')),
    );
    expect(enough.percentile).toBe(1);
  });

  it('only looks at the most recent window, so old history stops dragging', () => {
    const trend = summarise(
      series(
        null,
        verdict('worse', 'major'),
        verdict('worse', 'major'),
        verdict('improved', 'major'),
        verdict('improved', 'major'),
        verdict('improved', 'major'),
        verdict('improved', 'major'),
        verdict('improved', 'major'),
      ),
    );
    expect(trend.direction).toBe('better');
  });
});

describe('copy', () => {
  it('says nothing at all when there is nothing honest to say', () => {
    expect(describeTrend(summarise(series(null)))).toBeNull();
    expect(describeTrend(summarise(series(null, verdict('improved', 'slight'))))).toBeNull();
    expect(describeStanding(summarise(series(null)))).toBeNull();
  });

  it('names the direction once there is a run behind it', () => {
    const trend = summarise(
      series(null, verdict('improved', 'noticeable'), verdict('improved', 'noticeable')),
    );
    expect(describeTrend(trend)).toContain('better');
  });
});

describe('headlineFor', () => {
  it('never says "no photos yet" once a photo exists', () => {
    // Regression: a saved check-in whose judgement failed used to render as
    // "No photos yet" directly beside a "Checked in today" timestamp.
    expect(headlineFor(series(null, null), 'my acne')).toBe('Saved, but not judged yet');
    expect(headlineFor(series(null), 'my acne')).toContain('Baseline set');
    expect(headlineFor([], 'my acne')).toBe('No photos yet');
  });

  it('prefers a run over a single verdict', () => {
    const run = series(null, verdict('improved', 'noticeable'), verdict('improved', 'noticeable'));
    expect(headlineFor(run, 'my acne')).toContain('Trending better');
  });

  it('falls back to the latest verdict when there is no run yet, hedged', () => {
    // Still reports what the judge saw — but a single comparison is prefixed
    // so it does not read as a settled conclusion.
    expect(headlineFor(series(null, verdict('improved', 'major')), 'my acne')).toBe(
      'First read: my acne looks clearly better than your baseline.',
    );
  });
});

describe('weightOf', () => {
  it('knows when there is nothing to weigh', () => {
    expect(weightOf([])).toBe('none');
    expect(weightOf(series(null))).toBe('none');
  });

  it('calls a lone comparison what it is', () => {
    expect(weightOf(series(null, verdict('improved', 'major')))).toBe('single');
  });

  it('only calls it a run once there are two judged readings', () => {
    expect(weightOf(series(null, verdict('improved'), verdict('improved')))).toBe('run');
  });

  it('ignores unjudged check-ins when weighing', () => {
    // A photo that failed to get a verdict is not evidence of anything.
    expect(weightOf(series(null, verdict('improved'), null))).toBe('single');
  });

  it('does not state a lone reading as settled fact on a list', () => {
    // The judge gives the same confidence to a real change and to a framing
    // artefact, so one reading must not read like a conclusion.
    const one = headlineFor(series(null, verdict('improved', 'major')), 'my acne');
    expect(one).toMatch(/^First read:/);
    const run = headlineFor(
      series(null, verdict('improved', 'noticeable'), verdict('improved', 'noticeable')),
      'my acne',
    );
    expect(run).not.toMatch(/^First read:/);
  });
});
