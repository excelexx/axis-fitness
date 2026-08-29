/**
 * Capture — the real camera, with the design's ghost overlay and live quality
 * chips.
 *
 * The chips are measured, not decorative: every ~700 ms the current preview
 * frame is scored for sharpness, exposure and alignment against yesterday's
 * frame, and the ALIGNED pill only lights when the alignment score actually
 * clears the bar. Nothing about the preview is recorded until the shutter is
 * pressed. This older flow measures locally and uploads nothing.
 *
 * If there is no camera, or permission is refused, the same screen accepts a
 * picked file instead — which is also how "import existing photos" works.
 */

import { useCallback, useEffect, useRef, useState } from 'react';
import { assessFrame, type FrameQuality } from '../analysis/quality';
import type { CapturedFrame } from '../analysis/scan';
import {
  ANALYSIS_MAX_EDGE,
  encodeFromVideo,
  rasterFromFile,
  rasterFromVideo,
} from '../media/image';
import { useNavigation } from '../state/navigation';
import { useAppActions, useAppState } from '../state/store';
import { usePhoto } from '../state/usePhoto';
import styles from './Capture.module.css';
import { cx } from '../ui/cx';

type CameraState = 'starting' | 'live' | 'unavailable';

export function CaptureScreen() {
  const { captureModule: module, go } = useNavigation();
  const { data, busy } = useAppState();
  const actions = useAppActions();

  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const poses = data.modules[module].poses;
  const [frames, setFrames] = useState<CapturedFrame[]>([]);
  const [camera, setCamera] = useState<CameraState>('starting');
  const [quality, setQuality] = useState<FrameQuality | null>(null);
  const [ghostOn, setGhostOn] = useState(true);
  const [timerOn, setTimerOn] = useState(false);
  const [countdown, setCountdown] = useState(0);
  const [error, setError] = useState<string | null>(null);

  const poseIndex = frames.length;
  const pose = poses[poseIndex] ?? poses[0] ?? 'front';

  // Yesterday's frame in the same pose, for the ghost overlay.
  const previousScan = data.scans.filter((scan) => scan.module === module).at(-1);
  const referenceFrame = previousScan?.frames[poseIndex] ?? previousScan?.frames[0];
  const ghostUrl = usePhoto(referenceFrame?.blobId);

  // --- camera lifecycle ----------------------------------------------------
  useEffect(() => {
    let cancelled = false;

    void (async () => {
      if (!navigator.mediaDevices?.getUserMedia) {
        setCamera('unavailable');
        return;
      }
      try {
        const stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: module === 'face' ? 'user' : 'environment', width: { ideal: 1280 } },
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
      // Releasing the camera on unmount matters more than usual here: a
      // forgotten track leaves the indicator light on after the user has left.
      for (const track of streamRef.current?.getTracks() ?? []) track.stop();
      streamRef.current = null;
    };
  }, [module]);

  // --- live quality --------------------------------------------------------
  useEffect(() => {
    if (camera !== 'live') return;
    const timer = window.setInterval(() => {
      const video = videoRef.current;
      if (!video || video.videoWidth === 0) return;
      try {
        setQuality(assessFrame(rasterFromVideo(video, 240)));
      } catch {
        // A frame that is not ready yet is not an error worth showing.
      }
    }, 700);
    return () => {
      window.clearInterval(timer);
    };
  }, [camera]);

  const finish = useCallback(
    async (captured: readonly CapturedFrame[]) => {
      const scan = await actions.recordScan(module, captured);
      if (scan) {
        go('readout');
      } else {
        setFrames([]);
        setError('That capture could not be measured. Check the framing and try again.');
      }
    },
    [actions, go, module],
  );

  const shoot = useCallback(async () => {
    const video = videoRef.current;
    if (!video) return;
    setError(null);
    try {
      const raster = rasterFromVideo(video, ANALYSIS_MAX_EDGE);
      const { bytes, mimeType } = await encodeFromVideo(video);
      const next = [...frames, { pose, raster, encoded: bytes, mimeType }];
      if (next.length >= poses.length) {
        await finish(next);
      } else {
        setFrames(next);
      }
    } catch {
      setError('That frame could not be captured.');
    }
  }, [finish, frames, pose, poses.length]);

  const press = () => {
    if (!timerOn) {
      void shoot();
      return;
    }
    setCountdown(3);
  };

  useEffect(() => {
    if (countdown <= 0) return;
    const timer = window.setTimeout(() => {
      if (countdown === 1) {
        setCountdown(0);
        void shoot();
      } else {
        setCountdown(countdown - 1);
      }
    }, 1000);
    return () => {
      window.clearTimeout(timer);
    };
  }, [countdown, shoot]);

  const onFile = async (file: File | undefined) => {
    if (!file) return;
    setError(null);
    try {
      const { raster, encoded, mimeType } = await rasterFromFile(file);
      const next = [...frames, { pose, raster, encoded, mimeType }];
      if (next.length >= poses.length) await finish(next);
      else setFrames(next);
    } catch (decodeError) {
      setError(
        decodeError instanceof Error ? decodeError.message : 'That image could not be read.',
      );
    }
  };

  const aligned = quality ? quality.alignment > 0.7 && quality.sharpness > 0.3 : false;

  return (
    <div className={styles.capture}>
      <div className={styles.viewfinder}>
        {camera === 'unavailable' ? (
          <div className={styles.fallback}>
            <div className={styles.fallbackTitle}>No camera here</div>
            <p className={styles.fallbackText}>
              Axis could not open a camera — either this device has none, or permission was refused.
              You can still add a photo from your library; it is measured the same way and stored
              the same way.
            </p>
            <button
              type="button"
              className={styles.fileButton}
              onClick={() => {
                fileInputRef.current?.click();
              }}
            >
              Choose a photo for “{pose}”
            </button>
            {error ? <div className={styles.error}>{error}</div> : null}
          </div>
        ) : (
          <>
            <video ref={videoRef} className={styles.video} playsInline muted autoPlay />
            {ghostOn && ghostUrl ? (
              <img className={styles.ghostImage} src={ghostUrl} alt="" />
            ) : null}
            {ghostOn && !ghostUrl ? (
              <>
                <div className={styles.ghostOutline} />
                <div className={styles.ghostLabel}>
                  GHOST OVERLAY
                  <br />
                  no earlier frame yet
                </div>
              </>
            ) : null}

            <div className={styles.topRow}>
              <span className={styles.pill}>
                Frame {poseIndex + 1} of {poses.length} · {pose}
              </span>
              <span
                className={
                  aligned
                    ? cx(styles.pill, styles.pillAligned)
                    : cx(styles.pill, styles.pillWaiting)
                }
              >
                {aligned ? 'ALIGNED' : 'LINE UP'}
              </span>
            </div>

            <div className={styles.chips}>
              {quality ? (
                <>
                  <span
                    className={
                      quality.sharpness > 0.3 ? styles.chip : cx(styles.chip, styles.chipWarn)
                    }
                  >
                    {quality.sharpness > 0.3 ? 'focus ✓' : 'hold still'}
                  </span>
                  <span
                    className={
                      quality.exposure > 55 && quality.exposure < 205
                        ? styles.chip
                        : cx(styles.chip, styles.chipWarn)
                    }
                  >
                    light {Math.round((quality.exposure / 255) * 100)}%
                  </span>
                  {ghostUrl ? (
                    <span className={styles.chip}>
                      alignment {Math.round(quality.alignment * 100)}%
                    </span>
                  ) : null}
                </>
              ) : (
                <span className={styles.chip}>reading the frame…</span>
              )}
            </div>
            {error ? (
              <div className={styles.chips}>
                <span className={cx(styles.chip, styles.chipWarn)}>{error}</span>
              </div>
            ) : null}
          </>
        )}
      </div>

      <div className={styles.controls}>
        <button
          type="button"
          className={ghostOn ? styles.control : cx(styles.control, styles.controlOff)}
          onClick={() => {
            setGhostOn((value) => !value);
          }}
          aria-pressed={ghostOn}
        >
          Ghost
          <br />
          {ghostOn ? 'on' : 'off'}
        </button>

        <button
          type="button"
          className={styles.shutter}
          onClick={press}
          disabled={camera !== 'live' || busy || countdown > 0}
          aria-label={`Capture frame ${poseIndex + 1} of ${poses.length}`}
        >
          {countdown > 0 ? <span className={styles.countdown}>{countdown}</span> : null}
        </button>

        <button
          type="button"
          className={timerOn ? styles.control : cx(styles.control, styles.controlOff)}
          onClick={() => {
            setTimerOn((value) => !value);
          }}
          aria-pressed={timerOn}
        >
          3s
          <br />
          timer
        </button>
      </div>

      <input
        ref={fileInputRef}
        className={styles.hiddenInput}
        type="file"
        accept="image/*"
        onChange={(event) => {
          void onFile(event.target.files?.[0]);
          event.target.value = '';
        }}
      />
    </div>
  );
}
