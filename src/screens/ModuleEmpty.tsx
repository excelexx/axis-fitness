/**
 * The "not tracking yet" screen. A module stays dormant until the user starts
 * it explicitly — navigating to a module you have not started shows this, not
 * a camera that has already begun recording you.
 */

import type { ModuleId } from '../domain/types';
import { useNavigation } from '../state/navigation';
import { useAppActions } from '../state/store';
import { Overline, PrimaryButton, StepRow, TextButton } from '../ui/components';
import { Screen } from '../ui/Shell';
import styles from './ModuleEmpty.module.css';
import { cx, moduleClass } from '../ui/cx';

interface Copy {
  readonly overline: string;
  readonly blurb: string;
  readonly steps: readonly { title: string; text: string }[];
  readonly cta: string;
}

const COPY: Record<ModuleId, Copy> = {
  body: {
    overline: 'Body module',
    blurb:
      'Two photos a day builds a real record. Nothing gets estimated until there are three days of frames.',
    steps: [
      { title: 'Set your frame', text: 'Mark a spot on the floor. Same distance daily.' },
      {
        title: 'Shoot two frames',
        text: 'Rear for calves, front for waist. Ghost overlay lines you up.',
      },
      { title: 'Read the trend', text: 'Daily noise filtered out. You see the 7-day slope.' },
    ],
    cta: 'Start tracking my body',
  },
  face: {
    overline: 'Face module',
    blurb:
      'Skin moves on a 6–8 week cycle. Daily frames under the same light are what make that visible.',
    steps: [
      { title: 'Three angles', text: 'Front, left 45°, right 45°. Bare skin, no filter.' },
      { title: 'Fixed light', text: 'Colour is normalised, but the same room helps.' },
      { title: 'Weekly readout', text: 'Lesion count and redness, mapped by zone.' },
    ],
    cta: 'Start tracking my face',
  },
};

export function ModuleEmptyScreen({ module }: { module: ModuleId }) {
  const copy = COPY[module];
  const actions = useAppActions();
  const { go, goCapture } = useNavigation();

  const start = () => {
    void actions.startModule(module).then(() => {
      goCapture(module);
    });
  };

  return (
    <Screen className={cx(styles.empty, moduleClass(module))} label={copy.overline}>
      <Overline muted>{copy.overline}</Overline>
      <h1 className={styles.headline}>
        Not tracking
        <br />
        yet
      </h1>
      <p className={styles.blurb}>{copy.blurb}</p>

      <div className={styles.steps}>
        {copy.steps.map((step, index) => (
          <StepRow key={step.title} index={index + 1} title={step.title}>
            {step.text}
          </StepRow>
        ))}
      </div>

      <div className={styles.footer}>
        {/* True of THIS flow specifically: it measures on the device and
            uploads nothing. Face check-ins do send a photo to the model, so
            the claim has to name which flow it is about. */}
        <p className={styles.privacy}>
          These photos stay on your device — this flow measures them here and uploads nothing.
        </p>
        <PrimaryButton onClick={start}>{copy.cta}</PrimaryButton>
        <TextButton onClick={start}>Import existing photos</TextButton>
        {/* The goal parser used to hang off the tab bar's + button, which now
            creates a tracker. Kept reachable here, beside the flow it drives,
            rather than deleted along with its entry point. */}
        <TextButton
          onClick={() => {
            go('chat');
          }}
        >
          State a goal in words
        </TextButton>
      </div>
    </Screen>
  );
}
