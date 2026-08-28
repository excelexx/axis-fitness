/**
 * New goal — say it plainly, get back the measurement plan.
 *
 * The reply and the plan card are produced by src/goals/parser.ts on the
 * device. Nothing is sent anywhere, and the app can only offer to measure
 * things it can actually measure.
 */

import { useState } from 'react';
import { METRICS } from '../domain/metrics';
import { MAX_GOAL_TEXT } from '../domain/models';
import { parseGoal, type GoalPlan } from '../goals/parser';
import { useNavigation } from '../state/navigation';
import { useAppActions, useAppState } from '../state/store';
import { Chip, ChipRow, DarkButton } from '../ui/components';
import { ArrowUp } from '../ui/icons';
import styles from './Chat.module.css';
import { moduleClass } from '../ui/cx';

interface Turn {
  readonly id: number;
  readonly text: string;
  readonly plan: GoalPlan;
}

const EXAMPLES = [
  'Bigger calves without increasing my waist',
  'Clear up my acne',
  'Wider shoulders, waist under 32 inches',
];

export function ChatScreen() {
  const { data } = useAppState();
  const actions = useAppActions();
  const { go, goModule } = useNavigation();
  const [draft, setDraft] = useState('');
  const [turns, setTurns] = useState<Turn[]>([]);
  const [saving, setSaving] = useState(false);

  const send = (text: string) => {
    const trimmed = text.trim();
    if (trimmed.length === 0) return;
    setTurns((current) => [
      ...current,
      { id: current.length, text: trimmed, plan: parseGoal(trimmed) },
    ]);
    setDraft('');
  };

  const build = async (turn: Turn) => {
    setSaving(true);
    try {
      const created = await actions.addGoal(turn.text);
      const first = created[0];
      if (!first) return;
      goModule(first.module, data.modules[first.module].started);
    } finally {
      setSaving(false);
    }
  };

  return (
    <section className={styles.chat} aria-label="New goal">
      <header className={styles.header}>
        <h1 className={styles.title}>New goal</h1>
        <p className={styles.subtitle}>Say it plainly. Be specific.</p>
      </header>

      <div className={styles.thread}>
        {turns.length === 0 ? (
          <>
            <div className={styles.assistant}>
              Tell me what you are after. I will turn it into something measurable — a ratio, or a
              severity score — and build the daily scan set from that.
            </div>
            <div className={styles.examples}>
              {EXAMPLES.map((example) => (
                <button
                  key={example}
                  type="button"
                  className={styles.example}
                  onClick={() => {
                    send(example);
                  }}
                >
                  {example}
                </button>
              ))}
            </div>
          </>
        ) : null}

        {turns.map((turn) => (
          <ThreadTurn key={turn.id} turn={turn} onBuild={build} saving={saving} />
        ))}
      </div>

      <form
        className={styles.composer}
        onSubmit={(event) => {
          event.preventDefault();
          send(draft);
        }}
      >
        <input
          className={styles.input}
          value={draft}
          onChange={(event) => {
            setDraft(event.target.value.slice(0, MAX_GOAL_TEXT));
          }}
          placeholder={turns.length === 0 ? 'What do you want to change?' : 'Add another goal…'}
          maxLength={MAX_GOAL_TEXT}
          aria-label="Your goal"
        />
        <button
          type="submit"
          className={styles.send}
          disabled={draft.trim().length === 0}
          aria-label="Send"
        >
          <ArrowUp size={18} />
        </button>
      </form>

      <div className={styles.header}>
        <button
          type="button"
          className={styles.example}
          onClick={() => {
            go('today');
          }}
        >
          Back to today
        </button>
      </div>
    </section>
  );
}

function ThreadTurn({
  turn,
  onBuild,
  saving,
}: {
  turn: Turn;
  onBuild: (turn: Turn) => Promise<void>;
  saving: boolean;
}) {
  return (
    <>
      <div className={styles.user}>{turn.text}</div>
      <div className={styles.assistant}>{turn.plan.reply}</div>

      {turn.plan.understood ? (
        <>
          <div className={styles.plan}>
            {turn.plan.goals.map((goal) => (
              <div key={goal.module} className={moduleClass(goal.module)}>
                <div className={styles.planHeading}>
                  {goal.module === 'body' ? 'Lower body · daily' : 'Face · daily'}
                </div>
                <ChipRow>
                  {goal.metrics.map((metric) => (
                    <Chip key={metric}>{METRICS[metric].short.toLowerCase()}</Chip>
                  ))}
                </ChipRow>
              </div>
            ))}
            <div className={styles.planFooter}>
              {turn.plan.frames} frames · ~{turn.plan.seconds} sec a day · same light, same time
            </div>
          </div>
          <DarkButton
            onClick={() => {
              void onBuild(turn);
            }}
          >
            {saving ? 'Building…' : 'Build this scan set'}
          </DarkButton>
        </>
      ) : null}
    </>
  );
}
