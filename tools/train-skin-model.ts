/**
 * Trains the skin-typing model and writes `src/face/model/weights.ts`.
 *
 *   npm run train:skin
 *   npm run train:skin -- --size 12000 --folds 10 --seed 7
 *
 * The weights in the repository were produced by this script, from this
 * script's own corpus generator, at the seed recorded in the file header. It is
 * deterministic: same flags, same weights, byte for byte. That is the point —
 * a checked-in model nobody can reproduce is a magic constant, and the whole
 * argument for this approach over a downloaded network is that every step is
 * inspectable from inside the repository.
 *
 * To fine-tune on real labelled captures instead, replace `generateCorpus`
 * below with your own sample loader. The shape is a feature array in the order
 * of `FEATURE_IDS` plus a class index per head; nothing else in the pipeline
 * needs to change.
 */

import { writeFileSync } from 'node:fs';

import { FEATURE_IDS } from '../src/face/featureSchema';
import { HEAD_CLASSES, HEAD_IDS, serialiseModel, type HeadId } from '../src/face/model/classifier';
import { classCounts, generateCorpus } from '../src/face/model/corpus';
import {
  DEFAULT_TRAIN_OPTIONS,
  crossValidate,
  trainModel,
  type HeadMetrics,
  type TrainOptions,
} from '../src/face/model/train';

const OUTPUT = 'src/face/model/weights.ts';

interface Flags {
  readonly size: number;
  readonly seed: number;
  readonly folds: number;
  readonly epochs: number;
  readonly skipCrossValidation: boolean;
}

function parseFlags(argv: readonly string[]): Flags {
  const get = (name: string, fallback: number): number => {
    const index = argv.indexOf(`--${name}`);
    if (index === -1) return fallback;
    const value = Number(argv[index + 1]);
    return Number.isFinite(value) ? value : fallback;
  };
  return {
    size: get('size', 9000),
    seed: get('seed', DEFAULT_TRAIN_OPTIONS.seed),
    folds: get('folds', 5),
    epochs: get('epochs', DEFAULT_TRAIN_OPTIONS.epochs),
    skipCrossValidation: argv.includes('--no-cv'),
  };
}

function percent(value: number): string {
  return `${(value * 100).toFixed(1)}%`;
}

function describeHead(head: HeadId, metrics: HeadMetrics): string[] {
  const classes = HEAD_CLASSES[head];
  const lines = [
    `  ${head.padEnd(12)} accuracy ${percent(metrics.accuracy)}  macro-F1 ${metrics.macroF1.toFixed(3)}  ` +
      `log-loss ${metrics.meanLogLoss.toFixed(3)}  ECE ${metrics.calibrationError.toFixed(3)}`,
    `    when it answers: ${percent(metrics.selectiveAccuracy)} correct over ` +
      `${percent(metrics.coverage)} of frames (abstains on ${percent(metrics.abstentionRate)})`,
  ];
  lines.push(`    confusion (rows = actual, cols = predicted): ${classes.join(', ')}`);
  for (const [index, row] of metrics.confusion.entries()) {
    const label = (classes[index] ?? '?').padEnd(12);
    lines.push(`      ${label} ${row.map((count) => String(count).padStart(5)).join('')}`);
  }
  return lines;
}

function main(): void {
  const flags = parseFlags(process.argv.slice(2));
  const options: TrainOptions = {
    ...DEFAULT_TRAIN_OPTIONS,
    seed: flags.seed,
    epochs: flags.epochs,
  };

  console.log(`Generating ${flags.size} samples (seed ${flags.seed})…`);
  const corpus = generateCorpus({ size: flags.size, seed: flags.seed });

  const counts = classCounts(corpus);
  console.log('Class balance:');
  for (const head of HEAD_IDS) {
    const classes = HEAD_CLASSES[head];
    const summary = counts[head]
      .map((count, index) => `${classes[index] ?? index} ${count}`)
      .join('  ');
    console.log(`  ${head.padEnd(12)} ${summary}`);
  }

  let crossValidationSummary = 'skipped';
  if (!flags.skipCrossValidation) {
    console.log(`\nCross-validating over ${flags.folds} folds…`);
    const cv = crossValidate(corpus, options, flags.folds);
    const parts: string[] = [];
    for (const head of HEAD_IDS) {
      const entry = cv.perHead[head];
      console.log(
        `  ${head.padEnd(12)} accuracy ${percent(entry.accuracy)} ± ${percent(entry.spread)}  ` +
          `macro-F1 ${entry.macroF1.toFixed(3)}`,
      );
      parts.push(`${head} ${percent(entry.accuracy)} ± ${percent(entry.spread)}`);
    }
    crossValidationSummary = `${flags.folds}-fold: ${parts.join(', ')}`;
  }

  console.log('\nTraining the final model on the full corpus…');
  const { model, report } = trainModel(corpus, options);

  console.log(`\nHeld-out metrics (${report.validationSize} samples):`);
  for (const head of HEAD_IDS) {
    for (const line of describeHead(head, report.metrics[head])) console.log(line);
  }

  const serialised = serialiseModel(model);
  const header = [
    '/**',
    ' * Trained model weights. GENERATED FILE — do not edit by hand.',
    ' *',
    ' * Produced by `npm run train:skin` from the corpus generator in',
    ' * `corpus.ts`, which is a simulator of the feature extractor and not a set',
    ' * of photographs. Read the header of that file before trusting these',
    ' * numbers: they are a documented prior, and the model is meant to be',
    " * fine-tuned on the user's own corrections through `personalise.ts`.",
    ' *',
    ` * corpus            ${flags.size} samples, seed ${flags.seed}`,
    ` * features          ${FEATURE_IDS.length}`,
    ` * cross validation  ${crossValidationSummary}`,
    ' * held out          ' +
      HEAD_IDS.map((head) => `${head} ${percent(report.metrics[head].accuracy)}`).join(', '),
    ' * calibration       ' +
      HEAD_IDS.map(
        (head) =>
          `${head} T=${report.temperature[head].toFixed(2)} ECE=${report.metrics[head].calibrationError.toFixed(3)}`,
      ).join(', '),
    ' * selective         ' +
      HEAD_IDS.map(
        (head) =>
          `${head} ${percent(report.metrics[head].selectiveAccuracy)} over ${percent(report.metrics[head].coverage)}`,
      ).join(', '),
    ' */',
    '',
    "import type { SerialisedModel } from './classifier';",
    '',
    '/** The feature count these weights were trained against. */',
    `export const WEIGHTS_INPUT_SIZE = ${FEATURE_IDS.length};`,
    '',
    `export const SEED_WEIGHTS: SerialisedModel = ${JSON.stringify(serialised, null, 2)};`,
    '',
  ].join('\n');

  writeFileSync(OUTPUT, header, 'utf8');
  console.log(`\nWrote ${OUTPUT} (${(header.length / 1024).toFixed(1)} kB).`);
  console.log('Run `npx prettier --write ' + OUTPUT + '` to format it.');
}

main();
