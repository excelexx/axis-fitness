/**
 * Face check-in: the whole MVP loop on one screen.
 *
 * Name what you are watching, take a selfie, and every later selfie is judged
 * against the first one. The baseline is ghosted over the viewfinder because
 * lining the shot up by eye is the entire alignment strategy — standardising
 * the capture beats correcting for it afterwards, and it costs one image tag.
 */

import { useCallback, useEffect, useRef, useState } from 'react';
import { Screen } from '../ui/Shell';
import {
  Card,
  Paragraph,
  PrimaryButton,
  QuietButton,
  ScreenTitle,
  Segmented,
  TextButton,
} from '../ui/components';
import { encodeFromVideo, rasterFromBytes, rasterFromFile, rasterFromVideo } from '../media/image';
import { usePhoto } from '../state/usePhoto';
import { useAppActions } from '../state/store';
import { useNavigation } from '../state/navigation';
import { devApiKey, getJudge, loadApiKey, toDataUrl, JudgeRefusedError } from '../judge';
import type { Verdict } from '../judge';
import {
  createTarget,
  daysBetween,
  deleteTarget,
  describe,
  listCheckIns,
  listTargets,
  recordCheckIn,
  saveTarget,
  setCadence,
  type FaceCheckIn,
  type FaceTarget,
} from '../face/store';
import {
  describeStanding,
  describeTrend,
  SINGLE_READING_CAVEAT,
  summarise,
  weightOf,
} from '../face/trend';
import {
  cadenceFor,
  CADENCE_CHOICES,
  choiceForDays,
  daysForChoice,
  DEFAULT_CADENCE_CHOICE,
  tooSoonToTell,
  type CadenceChoice,
} from '../face/cadence';
import {
  compareCaptures,
  framingHint,
  framingHintText,
  skinFraction,
  type FramingHint,
} from '../face/comparability';
import styles from './FaceCheck.module.css';

type Camera = 'starting' | 'live' | 'unavailable';

/** Downscale used for the twice-a-second framing check. */
const HINT_RASTER_EDGE = 160;

export function FaceCheckScreen() {
  const actions = useAppActions();
  const { faceTargetId, go } = useNavigation();
  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const [targets, setTargets] = useState<FaceTarget[]>([]);
  const [targetId, setTargetId] = useState<string | null>(null);
  const [checkIns, setCheckIns] = useState<FaceCheckIn[]>([]);
  const [camera, setCamera] = useState<Camera>('starting');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [draft, setDraft] = useState('');
  const [adding, setAdding] = useState(false);
  const [cadenceChoice, setCadenceChoice] = useState<CadenceChoice>(DEFAULT_CADENCE_CHOICE);
  const [notice, setNotice] = useState<string | null>(null);
  const [apiKey, setApiKey] = useState<string>(devApiKey());
  const [hint, setHint] = useState<FramingHint | null>(null);
  const [confirmRemove, setConfirmRemove] = useState(false);
  const baselineSkinRef = useRef<number | null>(null);

  const target = targets.find((item) => item.id === targetId) ?? null;
  const baseline = checkIns[0];
  const latest = checkIns.length > 1 ? checkIns[checkIns.length - 1] : undefined;
  const ghostUrl = usePhoto(baseline?.blobId);
  const trend = summarise(checkIns);
  const cadence = target ? cadenceFor(target, checkIns, Date.now()) : null;
  const trendLine = describeTrend(trend);
  const weight = weightOf(checkIns);
  const standingLine = describeStanding(trend);
  const cameraActive = target !== null && !adding;

  // The key lives in the current account's local store, never in the bundle.
  useEffect(() => {
    void (async () => {
      const vault = actions.store();
      if (!vault?.isOpen) return;
      const stored = await loadApiKey(vault);
      if (stored.length > 0) setApiKey(stored);
    })();
  }, [actions]);

  // --- load ----------------------------------------------------------------
  useEffect(() => {
    void (async () => {
      const vault = actions.store();
      if (!vault?.isOpen) return;
      const loaded = await listTargets(vault);
      setTargets(loaded);
      // A tracker asked for by name wins over whatever was last open;
      // otherwise keep the current selection so the tab does not jump around.
      setTargetId((current) => faceTargetId ?? current ?? loaded[0]?.id ?? null);
    })();
  }, [actions, faceTargetId]);

  useEffect(() => {
    // An error belongs to the check-in that produced it, so switching or
    // creating a target must clear it — otherwise a failure on one tracker
    // reads as a failure on the next one you open.
    setError(null);
    setNotice(null);
    setConfirmRemove(false);
    void (async () => {
      const vault = actions.store();
      if (!vault?.isOpen || targetId === null) {
        setCheckIns([]);
        return;
      }
      setCheckIns(await listCheckIns(vault, targetId));
    })();
  }, [actions, targetId]);

  // Measure the baseline's framing once, so the live hint has something to
  // aim at. Cheap: one decode per baseline, not per frame.
  useEffect(() => {
    baselineSkinRef.current = null;
    setHint(null);
    void (async () => {
      const vault = actions.store();
      if (!vault?.isOpen || !baseline) return;
      const stored = await vault.getBlob(baseline.blobId).catch(() => undefined);
      if (!stored) return;
      const raster = await rasterFromBytes(stored.bytes, stored.mimeType).catch(() => null);
      if (raster) baselineSkinRef.current = skinFraction(raster);
    })();
  }, [actions, baseline]);

  // --- live framing hint ----------------------------------------------------
  useEffect(() => {
    if (camera !== 'live' || !baseline) return;
    // Twice a second is responsive enough to feel live without the decode
    // showing up as jank in the preview.
    const timer = window.setInterval(() => {
      const video = videoRef.current;
      const target = baselineSkinRef.current;
      if (!video || target === null) return;
      try {
        // 160px: skin fraction is a whole-frame statistic, so a small raster
        // gives the same answer as a full one for ~16x less work per tick.
        setHint(framingHint(target, skinFraction(rasterFromVideo(video, HINT_RASTER_EDGE))));
      } catch {
        // A frame that will not decode yet is not worth reporting.
      }
    }, 500);
    return () => {
      window.clearInterval(timer);
    };
  }, [camera, baseline]);

  // --- camera --------------------------------------------------------------
  useEffect(() => {
    // The creation screen has no <video>. Wait until a tracker exists so the
    // resolved stream can be attached to an actual preview element.
    if (!cameraActive) {
      setCamera('starting');
      return;
    }
    let cancelled = false;
    void (async () => {
      if (!navigator.mediaDevices?.getUserMedia) {
        setCamera('unavailable');
        return;
      }
      try {
        const stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: 'user', width: { ideal: 1280 } },
          audio: false,
        });
        if (cancelled) {
          for (const track of stream.getTracks()) track.stop();
          return;
        }
        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          await videoRef.current.play().catch(() => undefined);
        }
        setCamera('live');
      } catch {
        setCamera('unavailable');
      }
    })();
    return () => {
      cancelled = true;
      // Leaving a track running keeps the camera light on after you navigate away.
      for (const track of streamRef.current?.getTracks() ?? []) track.stop();
      streamRef.current = null;
    };
  }, [cameraActive]);

  const addTarget = async () => {
    const vault = actions.store();
    if (!vault?.isOpen || draft.trim() === '') return;
    // Everything on a face that people track is something they want less of;
    // "unspecified" stays available for anything that does not fit.
    const created = createTarget(draft, 'decrease', daysForChoice(cadenceChoice));
    await saveTarget(vault, created);
    setTargets((current) => [...current, created]);
    setTargetId(created.id);
    setDraft('');
    setAdding(false);
    setCadenceChoice(DEFAULT_CADENCE_CHOICE);
  };

  const changeCadence = async (choice: CadenceChoice) => {
    const vault = actions.store();
    if (!vault?.isOpen || target === null) return;
    const updated = await setCadence(vault, target, daysForChoice(choice));
    setTargets((current) => current.map((item) => (item.id === updated.id ? updated : item)));
  };

  const removeTarget = async () => {
    const vault = actions.store();
    if (!vault?.isOpen || target === null) return;
    await deleteTarget(vault, target.id);
    const remaining = targets.filter((item) => item.id !== target.id);
    setTargets(remaining);
    setTargetId(remaining[0]?.id ?? null);
    setCheckIns([]);
  };

  /**
   * One path for both sources.
   *
   * A photo from the library goes through exactly the same judging as a live
   * shot, which is what makes importing old pictures worth offering: the user
   * can start with months of history instead of an empty chart.
   */
  const submit = useCallback(
    async (capture: () => Promise<{ bytes: Uint8Array; mimeType: string }>) => {
      const vault = actions.store();
      if (!vault?.isOpen || target === null || busy) return;

      setBusy(true);
      setError(null);
      setNotice(null);
      try {
        const shot = await capture();

        // First photo is the baseline: nothing to compare it against yet.
        if (!baseline) {
          const created = await recordCheckIn(vault, {
            targetId: target.id,
            bytes: shot.bytes,
            mimeType: shot.mimeType,
            verdict: null,
            judgeId: null,
            error: null,
            seq: 0,
          });
          setCheckIns([created]);
          return;
        }

        const judge = getJudge(apiKey);
        const stored = await vault.getBlob(baseline.blobId);
        let verdict: Verdict | null = null;
        let judgeError: string | null = null;

        // Gate the PAIR before spending a call on it. Measured on real photos:
        // an exposure gap alone makes the judge report a confident direction on
        // skin that has not changed, and it does so while listing the exposure
        // difference in its own confounds. It will not police this; we do.
        const gate =
          stored === undefined
            ? null
            : compareCaptures(
                await rasterFromBytes(stored.bytes, stored.mimeType),
                await rasterFromBytes(shot.bytes, shot.mimeType),
              );

        // A warning does not stop the reading; it rides alongside it, because
        // a real improvement can also happen under different light and
        // throwing that away is the worse mistake.
        if (gate?.warning) setNotice(gate.warning);

        if (gate && !gate.ok) {
          judgeError = gate.reason;
        } else if (!judge) {
          judgeError =
            'No model key set yet, so this photo was saved without a verdict. Add one under You.';
        } else if (!stored) {
          judgeError = 'The baseline photo could not be read.';
        } else {
          try {
            verdict = await judge.compare({
              baseline: toDataUrl(stored.bytes, stored.mimeType),
              current: toDataUrl(shot.bytes, shot.mimeType),
              target: target.label,
              goal: target.goal,
              daysApart: daysBetween(baseline.at, Date.now()),
            });
          } catch (thrown) {
            judgeError =
              thrown instanceof JudgeRefusedError
                ? 'The model declined to analyse this photo.'
                : thrown instanceof Error
                  ? thrown.message
                  : 'The judge failed.';
          }
        }

        const created = await recordCheckIn(vault, {
          targetId: target.id,
          bytes: shot.bytes,
          mimeType: shot.mimeType,
          verdict,
          judgeId: verdict ? (judge?.id ?? null) : null,
          error: judgeError,
          seq: checkIns.length,
          // Kept whatever the outcome, including blocked pairs: the readings
          // the gate turned away are exactly the ones needed to tell later
          // whether it was turning away the right things.
          metrics: gate
            ? {
                framingRatio: gate.framingRatio,
                brightnessDelta: gate.brightnessDelta,
                blocked: !gate.ok,
                warned: gate.warning !== null,
              }
            : null,
        });
        setCheckIns((current) => [...current, created]);
        if (judgeError) setError(judgeError);
      } catch (thrown) {
        setError(thrown instanceof Error ? thrown.message : 'That photo could not be saved.');
      } finally {
        setBusy(false);
      }
    },
    [actions, apiKey, baseline, busy, target],
  );

  const shoot = useCallback(() => {
    const video = videoRef.current;
    if (!video) return;
    void submit(() => encodeFromVideo(video));
  }, [submit]);

  const importPhoto = useCallback(
    (file: File | undefined) => {
      if (!file) return;
      void submit(async () => {
        const { encoded, mimeType } = await rasterFromFile(file);
        return { bytes: encoded, mimeType };
      });
    },
    [submit],
  );

  // --- render --------------------------------------------------------------
  if (target === null || adding) {
    return (
      <Screen className={styles.faceCheck} label="Start a face check-in">
        <ScreenTitle>What do you want to watch?</ScreenTitle>
        <Paragraph>
          Name it the way you would say it — “my acne”, “under-eye puffiness”, “redness on my
          cheeks”. Your first selfie becomes the baseline, and every later one is compared against
          it.
        </Paragraph>
        <Card>
          <input
            className={styles.input}
            value={draft}
            onChange={(event) => {
              setDraft(event.target.value);
            }}
            onKeyDown={(event) => {
              if (event.key === 'Enter') void addTarget();
            }}
            placeholder="my acne"
            aria-label="What to watch"
            // iOS capitalises the first letter of a text input by default, which
            // turns "my acne" into "My acne" and puts words in the user's mouth.
            // The label is theirs, is shown back verbatim, and is sent to the
            // model as the thing to judge — so leave it exactly as typed.
            autoCapitalize="none"
            autoCorrect="off"
            spellCheck={false}
          />
          <div className={styles.cadenceLabel}>How often?</div>
          <Segmented
            options={CADENCE_CHOICES}
            value={cadenceChoice}
            onChange={setCadenceChoice}
            label="How often to check in"
          />
          <p className={styles.cadenceHint}>
            {cadenceChoice === 'Daily'
              ? 'Skin rarely changes overnight, so expect a lot of “no change”.'
              : 'You can change your mind later.'}
          </p>
          <PrimaryButton
            onClick={() => {
              void addTarget();
            }}
            disabled={draft.trim() === ''}
          >
            New face scan
          </PrimaryButton>
        </Card>
        {adding && (
          <TextButton
            onClick={() => {
              setAdding(false);
              setDraft('');
            }}
          >
            Cancel
          </TextButton>
        )}
        {apiKey.length === 0 && (
          <NoKeyNotice
            onOpenSettings={() => {
              go('profile');
            }}
          />
        )}
      </Screen>
    );
  }

  return (
    <Screen className={styles.faceCheck} label={`Check in on ${target.label}`}>
      <ScreenTitle>{target.label}</ScreenTitle>

      <div className={styles.viewfinder}>
        {camera === 'unavailable' ? (
          <p className={styles.fallback}>
            No camera available here — either this device has none, or permission was refused.
          </p>
        ) : (
          <>
            <video ref={videoRef} className={styles.video} playsInline muted />
            {ghostUrl && <img className={styles.ghost} src={ghostUrl} alt="" aria-hidden />}
            {hint !== null && (
              <div
                className={hint === 'good' ? styles.hintGood : styles.hint}
                role="status"
                aria-live="polite"
              >
                {framingHintText(hint)}
              </div>
            )}
          </>
        )}
      </div>

      <Paragraph>
        {baseline
          ? 'Line yourself up with the faded photo, then take the shot. Same spot and same light as last time is close enough.'
          : 'Take your first selfie — this becomes the baseline. If you already have older photos, start from one of those and you can see a comparison straight away instead of waiting.'}
      </Paragraph>

      <PrimaryButton onClick={shoot} disabled={camera !== 'live' || busy}>
        {busy ? 'Looking…' : baseline ? 'Check in' : 'Set baseline'}
      </PrimaryButton>

      {/* Also the cold-start path: an old photo from the library is judged the
          same way, so a new user can start with history instead of nothing. */}
      <input
        ref={fileInputRef}
        className={styles.fileInput}
        type="file"
        accept="image/*"
        aria-label="Use a photo from your library"
        onChange={(event) => {
          importPhoto(event.target.files?.[0]);
          event.target.value = '';
        }}
      />
      <QuietButton
        disabled={busy}
        onClick={() => {
          fileInputRef.current?.click();
        }}
      >
        {baseline ? 'Use a photo from your library' : 'Start from an existing photo'}
      </QuietButton>

      {error !== null && <p className={styles.error}>{error}</p>}
      {notice !== null && <p className={styles.warning}>{notice}</p>}
      {apiKey.length === 0 && (
        <NoKeyNotice
          onOpenSettings={() => {
            go('profile');
          }}
        />
      )}

      {latest?.verdict && (
        <Card>
          <div className={styles.verdictLine}>{describe(latest.verdict, target.label)}</div>
          {weight === 'single' && <div className={styles.standing}>{SINGLE_READING_CAVEAT}</div>}
          {baseline && tooSoonToTell(baseline.at, latest.at) && (
            // Shown alongside the verdict rather than replacing it. Acne does
            // not move in a few hours, so whatever direction the judge found
            // over that gap is far more likely to be capture noise.
            <div className={styles.standing}>
              That was less than a day after your baseline, which is too soon for a real change.
            </div>
          )}
          {latest.verdict.evidence.length > 0 && (
            <ul className={styles.list}>
              {latest.verdict.evidence.map((item) => (
                <li key={item}>{item}</li>
              ))}
            </ul>
          )}
          {latest.verdict.confounds.length > 0 && (
            <>
              {/* Shown, not hidden: a lighting or angle difference is the most
                  likely reason a verdict is wrong, and the user can act on it. */}
              <div className={styles.confoundLabel}>Worth knowing</div>
              <ul className={styles.list}>
                {latest.verdict.confounds.map((item) => (
                  <li key={item}>{item}</li>
                ))}
              </ul>
            </>
          )}
        </Card>
      )}

      {(trendLine !== null || standingLine !== null) && (
        <Card>
          {trendLine !== null && <div className={styles.verdictLine}>{trendLine}</div>}
          {standingLine !== null && <div className={styles.standing}>{standingLine}</div>}
        </Card>
      )}

      {cadence !== null && cadence.state === 'waiting' && <Paragraph>{cadence.label}.</Paragraph>}

      {checkIns.length > 0 && (
        <Paragraph>
          {checkIns.length === 1
            ? 'Baseline saved. Your next photo is the first one it can compare against.'
            : `${String(checkIns.length)} check-ins over ${String(daysBetween(baseline?.at ?? 0, latest?.at ?? 0))} days.`}
        </Paragraph>
      )}

      {checkIns.length > 1 && <History checkIns={checkIns} />}

      {/* Changeable after the fact: someone who picked Daily and is drowning
          in honest "no change" verdicts is exactly who needs to slow down, and
          they only find that out by living with it for a week. */}
      <div className={styles.cadenceLabel}>Checking in</div>
      <Segmented
        options={CADENCE_CHOICES}
        value={choiceForDays(target.cadenceDays)}
        onChange={(choice) => {
          void changeCadence(choice);
        }}
        label="How often to check in"
      />

      <div className={styles.switcher}>
        {targets
          .filter((item) => item.id !== target.id)
          .map((item) => (
            <QuietButton
              key={item.id}
              onClick={() => {
                setTargetId(item.id);
              }}
            >
              {item.label}
            </QuietButton>
          ))}
        <QuietButton
          onClick={() => {
            setAdding(true);
          }}
        >
          Track something else
        </QuietButton>
      </div>

      {/* Deleting is permanent — it removes locally stored photographs with no
          undo — so it gets the same tap-twice pattern as erasing the device,
          not a single click. */}
      <TextButton
        aria-label={
          confirmRemove
            ? `Confirm permanent deletion of “${target.label}” and its photos`
            : `Stop tracking “${target.label}” and delete its photos`
        }
        onClick={() => {
          if (confirmRemove) void removeTarget();
          else setConfirmRemove(true);
        }}
      >
        {confirmRemove ? 'Tap again to permanently delete' : 'Stop tracking and delete photos'}
      </TextButton>
      {confirmRemove && (
        <TextButton
          onClick={() => {
            setConfirmRemove(false);
          }}
        >
          Cancel
        </TextButton>
      )}
    </Screen>
  );
}

/**
 * The run of check-ins, newest first.
 *
 * Seeing the actual photographs matters more than any wording we could put on
 * a verdict: if two shots plainly differ in light or angle, the user can see
 * why a verdict looked odd, which no confidence number conveys.
 */
function History({ checkIns }: { checkIns: readonly FaceCheckIn[] }) {
  const newestFirst = [...checkIns].reverse();
  return (
    <>
      <div className={styles.confoundLabel}>History</div>
      <div className={styles.history}>
        {newestFirst.map((checkIn, index) => (
          <HistoryItem
            key={checkIn.id}
            checkIn={checkIn}
            isBaseline={index === newestFirst.length - 1}
          />
        ))}
      </div>
    </>
  );
}

function HistoryItem({ checkIn, isBaseline }: { checkIn: FaceCheckIn; isBaseline: boolean }) {
  const url = usePhoto(checkIn.blobId);
  const day = new Date(checkIn.at).toLocaleDateString(undefined, {
    day: 'numeric',
    month: 'short',
  });
  const mark = isBaseline
    ? 'base'
    : checkIn.verdict === null
      ? '—'
      : checkIn.verdict.direction === 'improved'
        ? '↑'
        : checkIn.verdict.direction === 'worse'
          ? '↓'
          : checkIn.verdict.direction === 'unchanged'
            ? '='
            : '?';

  return (
    <figure className={styles.historyItem}>
      {url === undefined ? (
        <div className={styles.historyBlank} />
      ) : (
        <img className={styles.historyImage} src={url} alt={`Check-in on ${day}`} />
      )}
      <figcaption className={styles.historyCaption}>
        <span className={styles.historyMark}>{mark}</span> {day}
      </figcaption>
    </figure>
  );
}

/**
 * Telling someone what is missing is only half of it; the other half is not
 * making them go and find the screen. Photos are still saved without a key, so
 * this informs rather than blocks — losing a check-in would be worse than
 * judging it late.
 */
function NoKeyNotice({ onOpenSettings }: { onOpenSettings: () => void }) {
  return (
    <div className={styles.keyPrompt}>
      <p className={styles.keyPromptText}>
        No model key yet, so check-ins are saved but not compared. The key is yours and stays in
        this account&rsquo;s local device storage.
      </p>
      <QuietButton onClick={onOpenSettings}>Add a model key</QuietButton>
    </div>
  );
}
