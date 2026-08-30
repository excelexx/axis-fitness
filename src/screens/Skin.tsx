/**
 * The skin screen: what was measured, what it means, and what to do.
 *
 * Three tabs rather than one long scroll, because the three questions have
 * different audiences on different days — "what is my skin type" is asked once,
 * "what changed" is asked weekly, and "what do I buy" is asked at the shop.
 *
 * Two decisions worth calling out:
 *
 * The face map is drawn from the same region constants the measurement uses.
 * A hand-drawn diagram would drift out of step with what is actually being
 * sampled, and a map that shows the wrong place is worse than no map.
 *
 * Every axis has a "not right?" control. That is not politeness — it is the
 * only route real labels have into the model, and burying it would leave the
 * app permanently reasoning from a simulator.
 */

import { useMemo, useState } from 'react';
import type { SkinCorrection } from '../domain/types';
import { rebuildAnalysis, type FaceAnalysis } from '../face/analyse';
import { HEAD_CLASSES, type HeadId } from '../face/model/classifier';
import { MIN_CORRECTIONS, personalisationSummary } from '../face/model/personalise';
import { REGION_IDS, REGION_LABEL, REGION_SHAPES, type RegionId } from '../face/regions';
import { EVIDENCE_LABEL, EVIDENCE_NOTE, PHASE_LABEL } from '../face/ingredients';
import { FREQUENCY_LABEL, type Routine, type RoutineStep } from '../face/routine';
import { ROUTINE_NOTE, STANDING_NOTES } from '../face/safety';
import { BAND_LABEL, describeDrivers, type SignScore } from '../face/signs';
import { HEAD_TO_AXIS, type AxisReading } from '../face/skinType';
import { useNavigation } from '../state/navigation';
import { useAppActions, useAppState } from '../state/store';
import { Overline, Paragraph, PrimaryButton, Segmented, TextButton } from '../ui/components';
import { cx, moduleClass } from '../ui/cx';
import { Screen } from '../ui/Shell';
import styles from './Skin.module.css';

const TABS = ['TYPE', 'SIGNS', 'PLAN'] as const;
type Tab = (typeof TABS)[number];

export function SkinScreen() {
  const { lastFace, data } = useAppState();
  const { goCapture } = useNavigation();
  const [tab, setTab] = useState<Tab>('TYPE');

  /**
   * The freshest reading available: the analysis from this session's scan if
   * there is one, otherwise rebuilt from the profile stored with the most
   * recent face scan. Without the fallback the screen would be empty every time
   * the app was reopened, which is most of the time.
   */
  const analysis = useMemo<FaceAnalysis | null>(() => {
    if (lastFace) return lastFace;
    const stored = [...data.scans]
      .reverse()
      .find((scan) => scan.module === 'face' && scan.face !== undefined);
    return stored?.face ? rebuildAnalysis(stored.face) : null;
  }, [lastFace, data.scans]);

  return (
    <Screen className={cx(styles.skin, moduleClass('face'))} label="Skin">
      <header className={styles.header}>
        <h1 className={styles.title}>Skin</h1>
        <Segmented options={TABS} value={tab} onChange={setTab} label="Section" />
      </header>

      {!analysis?.measured ? (
        <NoReading
          analysis={analysis}
          onScan={() => {
            goCapture('face');
          }}
        />
      ) : tab === 'TYPE' ? (
        <TypePanel analysis={analysis} corrections={data.corrections} />
      ) : tab === 'SIGNS' ? (
        <SignsPanel analysis={analysis} />
      ) : (
        <PlanPanel analysis={analysis} />
      )}
    </Screen>
  );
}

function NoReading({ analysis, onScan }: { analysis: FaceAnalysis | null; onScan: () => void }) {
  const blocking = analysis?.reliability.filter((finding) => finding.blocking) ?? [];

  return (
    <div className={styles.blank}>
      {analysis?.blocked ? (
        <>
          <Overline>Scan not usable</Overline>
          {blocking.map((finding) => (
            <Paragraph key={finding.issue}>{finding.message}</Paragraph>
          ))}
        </>
      ) : (
        <Paragraph>
          No skin reading yet. Capture the face module — three angles, bare skin, the same light
          each time — and the analysis appears here.
        </Paragraph>
      )}
      <PrimaryButton onClick={onScan}>Scan now</PrimaryButton>
    </div>
  );
}

/* ------------------------------------------------------------------ type -- */

function TypePanel({
  analysis,
  corrections,
}: {
  analysis: FaceAnalysis;
  corrections: readonly SkinCorrection[];
}) {
  const type = analysis.skinType;
  if (!type) return null;
  const summary = personalisationSummary(corrections);

  return (
    <div className={styles.panel}>
      <div className={styles.typeCard}>
        <div className={styles.code}>{type.code}</div>
        <div className={styles.typeName}>{type.name ?? 'Partial reading'}</div>
        <p className={styles.typeDescription}>{type.description}</p>
      </div>

      <section className={styles.section}>
        <Overline muted>How sure</Overline>
        <div className={styles.probabilities}>
          {HEAD_CLASSES.type.map((label, index) => {
            const value = type.primaryProbabilities[index] ?? 0;
            return (
              <div key={label} className={styles.probability}>
                <span className={styles.probabilityLabel}>{label}</span>
                <span className={styles.probabilityTrack}>
                  <span
                    className={styles.probabilityFill}
                    style={{ width: `${Math.round(value * 100)}%` }}
                  />
                </span>
                <span className={styles.probabilityValue}>{Math.round(value * 100)}%</span>
              </div>
            );
          })}
        </div>
        <p className={styles.note}>
          {type.primaryAbstained
            ? 'Too close to call from this photograph, so no type is claimed.'
            : `Calibrated on held-out data — when the model says ${Math.round(type.primaryConfidence * 100)}%, it is right about that often.`}
        </p>
      </section>

      <section className={styles.section}>
        <Overline muted>The four axes</Overline>
        {type.axes.map((axis) => (
          <AxisRow key={axis.axis} axis={axis} corrections={summary} />
        ))}
      </section>

      <PersonalisationNote corrections={corrections} />
    </div>
  );
}

function AxisRow({
  axis,
  corrections,
}: {
  axis: AxisReading;
  corrections: Record<HeadId, { count: number; active: boolean }>;
}) {
  const actions = useAppActions();
  const [open, setOpen] = useState(false);
  const head = (Object.keys(HEAD_TO_AXIS) as HeadId[]).find((id) => HEAD_TO_AXIS[id] === axis.axis);
  const entry = head ? corrections[head] : undefined;

  return (
    <div className={styles.axis}>
      <div className={styles.axisTop}>
        <span className={cx(styles.letter, axis.abstained && styles.letterUnsure)}>
          {axis.letter}
        </span>
        <span className={styles.axisText}>
          <span className={styles.axisLabel}>{axis.label}</span>
          <span className={styles.axisValue}>{axis.value}</span>
        </span>
        <span className={styles.axisConfidence}>
          {axis.abstained ? '—' : `${Math.round(axis.confidence * 100)}%`}
        </span>
      </div>
      <p className={styles.axisRationale}>{axis.rationale}</p>

      {head ? (
        <>
          <TextButton
            onClick={() => {
              setOpen(!open);
            }}
          >
            {open ? 'Never mind' : 'Not right?'}
          </TextButton>
          {open ? (
            <div className={styles.correct}>
              <p className={styles.correctHint}>
                Tell it what your skin actually is. {MIN_CORRECTIONS} corrections on an axis and it
                starts adjusting — on this device, from your scans, and nowhere else.
                {entry && entry.count > 0 ? ` ${entry.count} so far.` : ''}
              </p>
              <div className={styles.correctOptions}>
                {HEAD_CLASSES[head].map((label, index) => (
                  <button
                    key={label}
                    type="button"
                    className={styles.correctOption}
                    onClick={() => {
                      void actions.correctSkinReading(head, index);
                      setOpen(false);
                    }}
                  >
                    {label}
                  </button>
                ))}
              </div>
            </div>
          ) : null}
        </>
      ) : null}
    </div>
  );
}

function PersonalisationNote({ corrections }: { corrections: readonly SkinCorrection[] }) {
  const actions = useAppActions();
  const summary = personalisationSummary(corrections);
  const active = (Object.keys(summary) as HeadId[]).filter((head) => summary[head].active);

  if (active.length === 0) {
    return (
      <p className={styles.note}>
        The model has not been personalised yet. It is running on weights trained from a documented
        simulator, not from photographs — your corrections are the only real labels it will ever
        see.
      </p>
    );
  }

  return (
    <div className={styles.section}>
      <Overline muted>Personalised</Overline>
      <p className={styles.note}>
        Fine-tuned on {corrections.length} of your corrections, across{' '}
        {active.map((head) => head).join(', ')}. The adjustment is anchored to the original weights,
        so corrections move the boundary rather than replace it.
      </p>
      <TextButton onClick={() => void actions.resetPersonalisation()}>
        Reset personalisation
      </TextButton>
    </div>
  );
}

/* ----------------------------------------------------------------- signs -- */

const MAP_LAYERS = ['SHINE', 'REDNESS', 'TEXTURE'] as const;
type MapLayer = (typeof MAP_LAYERS)[number];

function SignsPanel({ analysis }: { analysis: FaceAnalysis }) {
  const [layer, setLayer] = useState<MapLayer>('SHINE');

  return (
    <div className={styles.panel}>
      {analysis.regionsUsed.length > 0 ? (
        <section className={styles.section}>
          <div className={styles.mapHead}>
            <Overline muted>Where</Overline>
            <Segmented options={MAP_LAYERS} value={layer} onChange={setLayer} label="Map layer" />
          </div>
          <FaceMap analysis={analysis} layer={layer} />
          <p className={styles.note}>
            Drawn from the same regions the measurement samples. Unshaded areas were out of frame or
            turned away and were not measured.
          </p>
        </section>
      ) : (
        /*
         * The map is a property of the photographs, and this reading was
         * rebuilt from the scan record — which is all that is kept once the
         * frames are gone. Drawing an empty face would suggest every region
         * measured as nothing, which is a different claim entirely.
         */
        <section className={styles.section}>
          <Overline muted>Where</Overline>
          <p className={styles.note}>
            The face map is rebuilt from the photographs, and this reading came from the stored scan
            rather than from frames. The readings below are unaffected — they were computed when the
            scan was taken. Run a new scan to see the map.
          </p>
        </section>
      )}

      <section className={styles.section}>
        <Overline muted>Readings</Overline>
        {[...analysis.signs]
          .sort((a, b) => b.severity * b.confidence - a.severity * a.confidence)
          .map((sign) => (
            <SignRow key={sign.id} sign={sign} />
          ))}
      </section>

      {analysis.referrals.length > 0 ? (
        <section className={styles.section}>
          <Overline muted>Worth an opinion</Overline>
          {analysis.referrals.map((referral) => (
            <div key={referral.id} className={styles.referral}>
              <div className={styles.referralHead}>{referral.headline}</div>
              <p className={styles.referralBody}>{referral.body}</p>
            </div>
          ))}
        </section>
      ) : null}

      <StandingNotes />
    </div>
  );
}

/** Region tints for the layer on show. Opacity is the measurement. */
function FaceMap({ analysis, layer }: { analysis: FaceAnalysis; layer: MapLayer }) {
  // The face-local frame runs roughly -1.4..1.4 across and -1.5..2.0 down.
  const scale = 52;
  const originX = 130;
  const originY = 96;

  const valueOf = (id: RegionId): number | null => {
    const reading = analysis.regions[id];
    if (!reading) return null;
    if (layer === 'SHINE') return reading.shine;
    if (layer === 'REDNESS') return reading.erythema;
    return reading.roughness;
  };

  return (
    <svg
      viewBox="0 0 260 250"
      className={styles.map}
      role="img"
      aria-label={`Face map — ${layer.toLowerCase()}`}
    >
      <ellipse
        cx={originX}
        cy={originY + 0.35 * scale}
        rx={1.35 * scale}
        ry={1.85 * scale}
        className={styles.mapOutline}
      />
      {REGION_IDS.map((id) => {
        const shape = REGION_SHAPES[id];
        const value = valueOf(id);
        return (
          <ellipse
            key={id}
            cx={originX + shape.u * scale}
            cy={originY + shape.v * scale}
            rx={shape.ru * scale}
            ry={shape.rv * scale}
            className={value === null ? styles.mapUnmeasured : styles.mapRegion}
            style={value === null ? undefined : { opacity: 0.12 + value * 0.78 }}
          >
            <title>
              {REGION_LABEL[id]}
              {value === null ? ' — not measured' : ` — ${Math.round(value * 100)}`}
            </title>
          </ellipse>
        );
      })}
      {/* Eyes and mouth, so the map reads as a face rather than a blob. */}
      <ellipse
        cx={originX - 0.5 * scale}
        cy={originY}
        rx={0.2 * scale}
        ry={0.1 * scale}
        className={styles.mapFeature}
      />
      <ellipse
        cx={originX + 0.5 * scale}
        cy={originY}
        rx={0.2 * scale}
        ry={0.1 * scale}
        className={styles.mapFeature}
      />
      <ellipse
        cx={originX}
        cy={originY + 1.12 * scale}
        rx={0.3 * scale}
        ry={0.1 * scale}
        className={styles.mapFeature}
      />
    </svg>
  );
}

function SignRow({ sign }: { sign: SignScore }) {
  return (
    <div className={styles.sign}>
      <div className={styles.signTop}>
        <span className={styles.signLabel}>{sign.label}</span>
        <span className={styles.signSeverity}>{sign.severity}</span>
      </div>
      <span className={styles.signTrack}>
        <span className={styles.signFill} style={{ width: `${sign.severity}%` }} />
      </span>
      <div className={styles.signMeta}>
        <span className={cx(styles.band, styles[`band${cap(sign.band)}`])}>
          {BAND_LABEL[sign.band]}
        </span>
        <span className={styles.signConfidence}>
          {Math.round(sign.confidence * 100)}% confidence
        </span>
      </div>
      <p className={styles.signDetail}>{sign.detail}</p>
      <p className={styles.signDrivers}>From {describeDrivers(sign.drivers)}.</p>
    </div>
  );
}

/* ------------------------------------------------------------------ plan -- */

function PlanPanel({ analysis }: { analysis: FaceAnalysis }) {
  const routine = analysis.routine;
  if (!routine) return null;

  return (
    <div className={styles.panel}>
      {routine.barrierFirst ? (
        <div className={styles.warning}>
          Every active is on hold. Dryness or reactivity is high enough that an active would make
          the thing it treats worse — repair first, then re-scan.
        </div>
      ) : null}

      <section className={styles.section}>
        <Overline muted>Morning</Overline>
        {routine.morning.map((step, index) => (
          <StepRow key={`${step.ingredient.id}-am`} index={index + 1} step={step} />
        ))}
      </section>

      <section className={styles.section}>
        <Overline muted>Evening</Overline>
        {routine.evening.map((step, index) => (
          <StepRow key={`${step.ingredient.id}-pm`} index={index + 1} step={step} />
        ))}
      </section>

      {/*
       * The week is here to resolve alternation and conflicts. When every
       * night is the same it resolves nothing, and seven identical rows are
       * noise that teaches the reader to skip the section on the routines
       * where it matters.
       */}
      {varies(routine) ? (
        <section className={styles.section}>
          <Overline muted>The week</Overline>
          <div className={styles.week}>
            {routine.week.map((night) => (
              <div key={night.night} className={styles.night}>
                <span className={styles.nightName}>{night.night}</span>
                <span className={styles.nightNote}>{night.note}</span>
              </div>
            ))}
          </div>
        </section>
      ) : null}

      <section className={styles.section}>
        <Overline muted>Introducing it</Overline>
        {routine.ramp.map((week) => (
          <div key={week.week} className={styles.ramp}>
            <span className={styles.rampWeek}>Week {week.week}</span>
            <span className={styles.rampBody}>
              <span className={styles.rampInstruction}>{week.instruction}</span>
              <span className={styles.rampWatch}>{week.watchFor}</span>
            </span>
          </div>
        ))}
      </section>

      <section className={styles.section}>
        <Overline muted>What to buy</Overline>
        {routine.shopping.map((item) => (
          <div key={item.ingredient.id} className={styles.shopping}>
            <div className={styles.shoppingTop}>
              <span className={styles.shoppingName}>{item.ingredient.name}</span>
              <span className={styles.shoppingPhase}>{PHASE_LABEL[item.phase]}</span>
            </div>
            <p className={styles.shoppingLook}>{item.look}</p>
            <p className={styles.shoppingWhy}>{item.why}</p>
            <p className={styles.shoppingInci}>On the label: {item.ingredient.inci.join(', ')}</p>
            <p className={styles.evidence} title={EVIDENCE_NOTE[item.ingredient.evidence]}>
              {EVIDENCE_LABEL[item.ingredient.evidence]} — {EVIDENCE_NOTE[item.ingredient.evidence]}
            </p>
            {item.ingredient.note ? (
              <p className={styles.shoppingNote}>{item.ingredient.note}</p>
            ) : null}
          </div>
        ))}
      </section>

      {routine.omitted.length > 0 ? (
        <section className={styles.section}>
          <Overline muted>Left out on purpose</Overline>
          {routine.omitted.slice(0, 6).map((omission) => (
            <p key={omission.ingredient.id} className={styles.omission}>
              <strong>{omission.ingredient.name}</strong> — {omission.reason}
            </p>
          ))}
        </section>
      ) : null}

      {routine.cautions.length > 0 ? (
        <section className={styles.section}>
          <Overline muted>Before you start</Overline>
          {routine.cautions.map((caution) => (
            <p key={caution} className={styles.caution}>
              {caution}
            </p>
          ))}
        </section>
      ) : null}

      <p className={styles.note}>{ROUTINE_NOTE}</p>
      <StandingNotes />
    </div>
  );
}

/** True when at least one night differs from the others. */
function varies(routine: Routine): boolean {
  const first = routine.week[0];
  if (!first) return false;
  return routine.week.some((night) => night.note !== first.note);
}

function StepRow({ index, step }: { index: number; step: RoutineStep }) {
  return (
    <div className={styles.step}>
      <span className={styles.stepIndex}>{index}</span>
      <span className={styles.stepBody}>
        <span className={styles.stepName}>{step.ingredient.name}</span>
        <span className={styles.stepFrequency}>{FREQUENCY_LABEL[step.frequency]}</span>
        <span className={styles.stepReason}>{step.reason}</span>
        <span className={styles.stepUse}>{step.ingredient.use}</span>
      </span>
    </div>
  );
}

function StandingNotes() {
  return (
    <section className={styles.notes}>
      {STANDING_NOTES.map((note) => (
        <p key={note} className={styles.standing}>
          {note}
        </p>
      ))}
    </section>
  );
}

function cap(value: string): string {
  return value.charAt(0).toUpperCase() + value.slice(1);
}
