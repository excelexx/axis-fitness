/**
 * Synthetic faces with known ground truth.
 *
 * The skin pipeline cannot be tested on photographs — there are none in the
 * repository and there should not be. What it can be tested on is a frame built
 * to contain exactly one thing: a face with shine and otherwise identical to a
 * face without it, so an assertion that oiliness rises is an assertion about
 * the operator rather than about a picture.
 *
 * The proportions match the anthropometric means the region map assumes, so a
 * fixture face is one the landmark finder should locate cleanly. That is itself
 * worth testing — `geometry.test.ts` checks the located points against the
 * numbers used to draw them.
 */

import type { Raster } from '../analysis/pixels';
import { mulberry32 } from '../lib/prng';
import { solid, type Rgb } from './raster';

export const FACE_WIDTH = 420;
export const FACE_HEIGHT = 520;

/** Where everything is drawn. Tests assert the finder recovers these. */
export const TRUTH = {
  centreX: 210,
  centreY: 270,
  radiusX: 120,
  radiusY: 165,
  eyeY: 230,
  eyeOffset: 52,
  mouthY: 347,
} as const;

/** Micro-relief on a real cheek, in luma units at this resolution. */
export const DEFAULT_GRAIN = 11;

const BACKGROUND: Rgb = { r: 46, g: 58, b: 92 };
const SKIN: Rgb = { r: 218, g: 168, b: 140 };
const DARK: Rgb = { r: 44, g: 34, b: 32 };
const LIP: Rgb = { r: 158, g: 84, b: 78 };

export interface FaceOptions {
  /** 0..1 specular film over the T-zone. */
  readonly shineT?: number;
  /** 0..1 specular film over the cheeks and jaw. */
  readonly shineU?: number;
  /** 0..1 achromatic scale on the outer face. */
  readonly flaking?: number;
  /** Horizontal forehead lines, 0..1. */
  readonly foreheadLines?: number;
  /** Radiating lines at the eye corners, 0..1. */
  readonly crowsFeet?: number;
  /** Darkness under the eyes, 0..1. */
  readonly underEyeShadow?: number;
  /** Count of inflamed spots. */
  readonly lesions?: number;
  /** Count of flat pigmented marks. */
  readonly spots?: number;
  /** Density of small dark pore openings over the T-zone, 0..1. */
  readonly pores?: number;
  /** Overall redness lift, 0..1. */
  readonly redness?: number;
  /** Multiplies the skin colour — a darker or lighter subject. */
  readonly toneScale?: number;
  /**
   * Fine random surface texture, in luma units. Defaults to a realistic amount:
   * real skin is never featureless, and a frame with no micro-texture at all is
   * exactly what the reliability gate is built to refuse. Pass 0 to test that.
   */
  readonly grain?: number;
  readonly seed?: number;
}

export function syntheticFace(options: FaceOptions = {}): Raster {
  const seed = options.seed ?? 11;
  const random = mulberry32(seed);
  const raster = solid(FACE_WIDTH, FACE_HEIGHT, BACKGROUND);

  const tone = options.toneScale ?? 1;
  const base: Rgb = {
    r: clampByte(SKIN.r * tone + (options.redness ?? 0) * 24),
    g: clampByte(SKIN.g * tone - (options.redness ?? 0) * 10),
    b: clampByte(SKIN.b * tone - (options.redness ?? 0) * 10),
  };

  // --- the face itself ----------------------------------------------------
  forEachInEllipse(TRUTH.centreX, TRUTH.centreY, TRUTH.radiusX, TRUTH.radiusY, (x, y) => {
    const grain = (random() - 0.5) * 2 * (options.grain ?? DEFAULT_GRAIN);
    write(raster, x, y, {
      r: clampByte(base.r + grain),
      g: clampByte(base.g + grain),
      b: clampByte(base.b + grain),
    });
  });

  // --- shine: bright and desaturated, which is what the operator looks for -
  const shineT = options.shineT ?? 0;
  if (shineT > 0) {
    // Forehead band and nose, the two places sebum actually shows.
    specular(raster, random, TRUTH.centreX, TRUTH.eyeY - 78, 96, 42, shineT);
    specular(raster, random, TRUTH.centreX, TRUTH.eyeY + 46, 26, 42, shineT);
  }
  const shineU = options.shineU ?? 0;
  if (shineU > 0) {
    specular(raster, random, TRUTH.centreX - 82, TRUTH.eyeY + 82, 44, 42, shineU);
    specular(raster, random, TRUTH.centreX + 82, TRUTH.eyeY + 82, 44, 42, shineU);
  }

  // --- flaking: small achromatic bright scales ----------------------------
  const flaking = options.flaking ?? 0;
  if (flaking > 0) {
    const count = Math.round(flaking * 900);
    for (let i = 0; i < count; i += 1) {
      const side = random() < 0.5 ? -1 : 1;
      const x = Math.round(TRUTH.centreX + side * (48 + random() * 62));
      const y = Math.round(TRUTH.eyeY + 40 + random() * 130);
      const lift = 26 + random() * 22;
      // Lifting all three channels equally is what makes it read as scale
      // rather than as an inflamed papule.
      addTo(raster, x, y, lift, lift, lift);
      addTo(raster, x + 1, y, lift * 0.6, lift * 0.6, lift * 0.6);
    }
  }

  // --- lines: dark horizontal or radiating creases ------------------------
  const foreheadLines = options.foreheadLines ?? 0;
  if (foreheadLines > 0) {
    // Three pixels deep: at the working resolution a one-pixel crease falls
    // below the smallest filter scale, which is true of real photographs too.
    for (let row = 0; row < 4; row += 1) {
      const y = TRUTH.eyeY - 100 + row * 20;
      for (let x = TRUTH.centreX - 78; x <= TRUTH.centreX + 78; x += 1) {
        const depth = 34 * foreheadLines;
        for (const [dy, weight] of [
          [-1, 0.5],
          [0, 1],
          [1, 0.9],
          [2, 0.4],
        ] as const) {
          addTo(raster, x, y + dy, -depth * weight, -depth * weight * 0.9, -depth * weight * 0.85);
        }
      }
    }
  }

  const crowsFeet = options.crowsFeet ?? 0;
  if (crowsFeet > 0) {
    for (const side of [-1, 1]) {
      for (let ray = -2; ray <= 2; ray += 1) {
        const angle = (ray * 16 * Math.PI) / 180;
        for (let step = 0; step < 30; step += 1) {
          const x = Math.round(
            TRUTH.centreX + side * (TRUTH.eyeOffset + 26 + step * Math.cos(angle)),
          );
          const y = Math.round(TRUTH.eyeY + step * Math.sin(angle));
          const depth = 32 * crowsFeet;
          for (const [dy, weight] of [
            [0, 1],
            [1, 0.85],
            [2, 0.4],
          ] as const) {
            addTo(
              raster,
              x,
              y + dy,
              -depth * weight,
              -depth * weight * 0.9,
              -depth * weight * 0.85,
            );
          }
        }
      }
    }
  }

  // --- under-eye shadow ---------------------------------------------------
  const shadow = options.underEyeShadow ?? 0;
  if (shadow > 0) {
    for (const side of [-1, 1]) {
      forEachInEllipse(TRUTH.centreX + side * TRUTH.eyeOffset, TRUTH.eyeY + 34, 40, 20, (x, y) => {
        const depth = 44 * shadow;
        // Bluer as well as darker — the vascular signature.
        addTo(raster, x, y, -depth, -depth * 0.9, -depth * 0.45);
      });
    }
  }

  // --- pores: small, round, dark, all one size ---------------------------
  const pores = options.pores ?? 0;
  if (pores > 0) {
    const count = Math.round(pores * 520);
    for (let i = 0; i < count; i += 1) {
      const x = Math.round(TRUTH.centreX + (random() - 0.5) * 150);
      const y = Math.round(TRUTH.eyeY + 10 + random() * 110);
      const depth = 22 + random() * 10;
      addTo(raster, x, y, -depth, -depth * 0.95, -depth * 0.9);
      addTo(raster, x + 1, y, -depth * 0.8, -depth * 0.75, -depth * 0.7);
      addTo(raster, x, y + 1, -depth * 0.8, -depth * 0.75, -depth * 0.7);
      addTo(raster, x + 1, y + 1, -depth * 0.6, -depth * 0.55, -depth * 0.5);
    }
  }

  // --- lesions and marks --------------------------------------------------
  placeBlobs(random, options.lesions ?? 0, 4.2, (x, y, dx, dy, r) => {
    const fade = 1 - Math.sqrt(dx * dx + dy * dy) / r;
    addTo(raster, x, y, 42 * fade, -16 * fade, -14 * fade);
  });
  placeBlobs(random, options.spots ?? 0, 6.5, (x, y, dx, dy, r) => {
    const fade = 1 - Math.sqrt(dx * dx + dy * dy) / r;
    addTo(raster, x, y, -30 * fade, -26 * fade, -20 * fade);
  });

  // --- eyes and mouth, drawn last so nothing above overwrites them --------
  for (const side of [-1, 1]) {
    forEachInEllipse(TRUTH.centreX + side * TRUTH.eyeOffset, TRUTH.eyeY, 20, 10, (x, y) => {
      write(raster, x, y, DARK);
    });
    // Brows, which is what makes the eye band a strong dark row.
    forEachInEllipse(TRUTH.centreX + side * TRUTH.eyeOffset, TRUTH.eyeY - 24, 26, 5, (x, y) => {
      write(raster, x, y, DARK);
    });
  }
  forEachInEllipse(TRUTH.centreX, TRUTH.mouthY, 34, 11, (x, y) => {
    write(raster, x, y, LIP);
  });

  return raster;
}

/**
 * A specular patch: raises the minimum channel, which is exactly what the
 * detector thresholds on, rather than simply brightening the pixel.
 */
function specular(
  raster: Raster,
  random: () => number,
  cx: number,
  cy: number,
  rx: number,
  ry: number,
  strength: number,
): void {
  forEachInEllipse(cx, cy, rx, ry, (x, y, dx, dy) => {
    const falloff = Math.max(0, 1 - Math.hypot(dx / rx, dy / ry));
    const lift = strength * 52 * falloff * (0.85 + random() * 0.3);
    addTo(raster, x, y, lift, lift, lift * 1.05);
  });
}

function placeBlobs(
  random: () => number,
  count: number,
  radius: number,
  paint: (x: number, y: number, dx: number, dy: number, r: number) => void,
): void {
  for (let i = 0; i < count; i += 1) {
    // Deterministic but scattered, and kept well inside the face ellipse.
    const angle = random() * Math.PI * 2;
    const distance = Math.sqrt(random()) * 0.72;
    const cx = TRUTH.centreX + Math.cos(angle) * TRUTH.radiusX * distance;
    const cy = TRUTH.centreY + Math.sin(angle) * TRUTH.radiusY * distance;
    for (let dy = -radius; dy <= radius; dy += 1) {
      for (let dx = -radius; dx <= radius; dx += 1) {
        if (dx * dx + dy * dy > radius * radius) continue;
        paint(Math.round(cx + dx), Math.round(cy + dy), dx, dy, radius);
      }
    }
  }
}

function forEachInEllipse(
  cx: number,
  cy: number,
  rx: number,
  ry: number,
  visit: (x: number, y: number, dx: number, dy: number) => void,
): void {
  for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y += 1) {
    for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x += 1) {
      const dx = x - cx;
      const dy = y - cy;
      if ((dx / rx) ** 2 + (dy / ry) ** 2 <= 1) visit(x, y, dx, dy);
    }
  }
}

function write(raster: Raster, x: number, y: number, colour: Rgb): void {
  if (x < 0 || y < 0 || x >= raster.width || y >= raster.height) return;
  const p = (y * raster.width + x) * 4;
  raster.data[p] = colour.r;
  raster.data[p + 1] = colour.g;
  raster.data[p + 2] = colour.b;
  raster.data[p + 3] = 255;
}

function addTo(raster: Raster, x: number, y: number, r: number, g: number, b: number): void {
  if (x < 0 || y < 0 || x >= raster.width || y >= raster.height) return;
  const p = (y * raster.width + x) * 4;
  raster.data[p] = clampByte((raster.data[p] ?? 0) + r);
  raster.data[p + 1] = clampByte((raster.data[p + 1] ?? 0) + g);
  raster.data[p + 2] = clampByte((raster.data[p + 2] ?? 0) + b);
}

function clampByte(value: number): number {
  return Math.min(255, Math.max(0, Math.round(value)));
}

/** A frame with no face in it at all. */
export function notAFace(): Raster {
  return solid(FACE_WIDTH, FACE_HEIGHT, BACKGROUND);
}
