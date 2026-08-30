/**
 * Anatomical regions of the face.
 *
 * Every region is defined once, in a face-local frame rather than in pixels:
 * the origin is the midpoint between the eyes, the u axis runs along the eye
 * line, and one unit is the interocular distance. That choice does three
 * things at once — it makes the definitions independent of camera distance, it
 * cancels head roll for free, and it lets the vertical proportions stretch to
 * the face actually in frame instead of assuming an average one.
 *
 * The constants below are in interocular units and come from the standard
 * anthropometric proportions: the eye line sits about 1.43 units below the
 * hairline, the mouth about 1.12 units below the eye line, the alar base about
 * 0.8.
 *
 * Both halves are then rescaled by what was actually measured, and for a
 * reason worth stating. The landmark finder locates the eye line from the
 * darkest band in the upper face, and on most faces that band contains the brow
 * as well as the eye — so the "eye line" it returns sits a little high, by an
 * amount that depends on the person's brows. Anchoring the upper face to the
 * distance between that line and the top of the face blob, rather than to the
 * interocular distance, cancels the error: whatever the finder called the eye
 * line, the forehead is still the space between it and the hairline.
 */

import { erode, type FaceGeometry, type Point } from './geometry';

export const REGION_IDS = [
  'forehead',
  'glabella',
  'periorbitalLeft',
  'periorbitalRight',
  'crowsFeetLeft',
  'crowsFeetRight',
  'cheekLeft',
  'cheekRight',
  'nose',
  'nasolabialLeft',
  'nasolabialRight',
  'perioral',
  'chin',
  'jawLeft',
  'jawRight',
] as const;

export type RegionId = (typeof REGION_IDS)[number];

export const REGION_LABEL: Record<RegionId, string> = {
  forehead: 'Forehead',
  glabella: 'Between brows',
  periorbitalLeft: 'Under eye · left',
  periorbitalRight: 'Under eye · right',
  crowsFeetLeft: 'Eye corner · left',
  crowsFeetRight: 'Eye corner · right',
  cheekLeft: 'Cheek · left',
  cheekRight: 'Cheek · right',
  nose: 'Nose',
  nasolabialLeft: 'Smile line · left',
  nasolabialRight: 'Smile line · right',
  perioral: 'Around the mouth',
  chin: 'Chin',
  jawLeft: 'Jaw · left',
  jawRight: 'Jaw · right',
};

/** The oily belt. Sebaceous gland density is highest here on almost everyone. */
export const T_ZONE: readonly RegionId[] = ['forehead', 'glabella', 'nose'];

/** The dry belt, and the one that shows dehydration first. */
export const U_ZONE: readonly RegionId[] = [
  'cheekLeft',
  'cheekRight',
  'jawLeft',
  'jawRight',
  'chin',
];

export interface RegionShape {
  readonly u: number;
  readonly v: number;
  readonly ru: number;
  readonly rv: number;
  /**
   * Which vertical anchor rescales this shape: the forehead's own height for
   * anything above the eye line, the eye-to-mouth distance for anything below.
   */
  readonly band: 'upper' | 'lower';
}

/**
 * Region shapes, in interocular units. Ellipses rather than rectangles because
 * a rectangle over the cheek clips the jaw line and the corner of the mouth,
 * and those pixels are the ones that most often carry shadow.
 */
/**
 * Exported because the readout's face map draws the same shapes. Drawing the
 * map from its own hand-placed coordinates would let the picture drift away
 * from what was actually measured, which is the one thing a map like this must
 * not do.
 */
export const REGION_SHAPES: Record<RegionId, RegionShape> = {
  forehead: { u: 0, v: -0.92, ru: 1.02, rv: 0.5, band: 'upper' },
  glabella: { u: 0, v: -0.26, ru: 0.3, rv: 0.22, band: 'upper' },
  periorbitalLeft: { u: -0.5, v: 0.34, ru: 0.42, rv: 0.24, band: 'lower' },
  periorbitalRight: { u: 0.5, v: 0.34, ru: 0.42, rv: 0.24, band: 'lower' },
  crowsFeetLeft: { u: -1.04, v: 0.06, ru: 0.3, rv: 0.3, band: 'lower' },
  crowsFeetRight: { u: 1.04, v: 0.06, ru: 0.3, rv: 0.3, band: 'lower' },
  cheekLeft: { u: -0.8, v: 0.8, ru: 0.44, rv: 0.42, band: 'lower' },
  cheekRight: { u: 0.8, v: 0.8, ru: 0.44, rv: 0.42, band: 'lower' },
  nose: { u: 0, v: 0.45, ru: 0.3, rv: 0.42, band: 'lower' },
  nasolabialLeft: { u: -0.47, v: 1.0, ru: 0.22, rv: 0.28, band: 'lower' },
  nasolabialRight: { u: 0.47, v: 1.0, ru: 0.22, rv: 0.28, band: 'lower' },
  perioral: { u: 0, v: 1.14, ru: 0.62, rv: 0.28, band: 'lower' },
  chin: { u: 0, v: 1.6, ru: 0.44, rv: 0.3, band: 'lower' },
  jawLeft: { u: -0.95, v: 1.32, ru: 0.34, rv: 0.44, band: 'lower' },
  jawRight: { u: 0.95, v: 1.32, ru: 0.34, rv: 0.44, band: 'lower' },
};

/** The offsets the shape constants were written against, in interocular units. */
const REFERENCE_MOUTH_V = 1.12;
const REFERENCE_BROW_TO_TOP = 1.43;

export interface FaceFrame {
  readonly origin: Point;
  readonly unit: number;
  readonly cos: number;
  readonly sin: number;
  /** Vertical scale below the eye line, from the measured mouth position. */
  readonly vScale: number;
  /** Vertical scale above it, from the measured height of the forehead. */
  readonly vScaleUp: number;
  toLocal: (x: number, y: number) => { u: number; v: number };
  toImage: (u: number, v: number) => Point;
}

/**
 * The transform between image pixels and face-local coordinates. Built once per
 * analysis and handed to everything that needs to ask "where on the face is
 * this pixel", so the proportions live in exactly one place.
 */
export function faceFrame(geometry: FaceGeometry): FaceFrame {
  const origin = {
    x: (geometry.leftEye.x + geometry.rightEye.x) / 2,
    y: (geometry.leftEye.y + geometry.rightEye.y) / 2,
  };
  const unit = Math.max(4, geometry.interocular);
  const radians = (geometry.roll * Math.PI) / 180;
  const cos = Math.cos(radians);
  const sin = Math.sin(radians);

  const measuredMouthV = (geometry.mouth.y - origin.y) / unit;
  const vScale = clamp(measuredMouthV / REFERENCE_MOUTH_V, 0.7, 1.5);

  const measuredUpper = (origin.y - geometry.box.y) / unit;
  const vScaleUp = clamp(measuredUpper / REFERENCE_BROW_TO_TOP, 0.5, 1.6);

  return {
    origin,
    unit,
    cos,
    sin,
    vScale,
    vScaleUp,
    toLocal(x: number, y: number) {
      const dx = x - origin.x;
      const dy = y - origin.y;
      return { u: (dx * cos + dy * sin) / unit, v: (-dx * sin + dy * cos) / unit };
    },
    toImage(u: number, v: number) {
      const su = u * unit;
      const sv = v * unit;
      return { x: origin.x + su * cos - sv * sin, y: origin.y + su * sin + sv * cos };
    },
  };
}

export interface RegionMap {
  readonly frame: FaceFrame;
  readonly masks: Record<RegionId, Uint8Array>;
  readonly areas: Record<RegionId, number>;
  /** Every region unioned — the face surface actually being measured. */
  readonly all: Uint8Array;
  readonly allArea: number;
}

/**
 * Build every region mask in one pass over the pixels.
 *
 * One pass rather than fifteen matters: this runs on a phone, on up to three
 * frames, and the naive version walks 200k pixels per region.
 */
export function buildRegions(geometry: FaceGeometry): RegionMap {
  const { width, height } = geometry;
  const frame = faceFrame(geometry);

  /*
   * Pull every region a few pixels inside the skin.
   *
   * This is not tidiness. The skin mask's boundary is the silhouette, the lash
   * line and the edge of the lips, and across all three the luma steps by a
   * hundred units in one pixel. Every derivative operator downstream — the
   * ridge filter especially — reads that step as enormous structure, so a
   * perfectly smooth forehead measures as heavily lined purely because the
   * region touches the hairline. Eroding first is what makes "texture" mean
   * texture rather than outline.
   */
  const inset = Math.max(2, Math.round(frame.unit / 25));
  const eroded = erode(geometry.skinOnly, width, height, inset);

  /*
   * Then cut out the eyes and the mouth explicitly.
   *
   * Erosion is not enough for either. Lips pass a chrominance skin gate — they
   * are skin-coloured, which is exactly why the gate finds faces — so they
   * survive into the mask and put a hard red edge through the middle of the
   * perioral region, where it reads as a deep line on every face. The lash line
   * does the same to the under-eye region. Both are in known places, because
   * the landmark finder just found them, so the honest fix is to exclude them
   * by position rather than to hope a threshold does it.
   */
  const skinOnly = new Uint8Array(eroded.length);
  const mouthRadiusU = 0.5;
  const mouthRadiusV = 0.26;
  const eyeRadiusU = 0.34;
  const eyeRadiusV = 0.22;
  for (let i = 0; i < eroded.length; i += 1) {
    if (eroded[i] !== 1) continue;
    const x = i % width;
    const y = (i - x) / width;
    const { u, v } = frame.toLocal(x, y);

    const mouthV = (geometry.mouth.y - frame.origin.y) / frame.unit;
    const mouthU = (geometry.mouth.x - frame.origin.x) / frame.unit;
    if (((u - mouthU) / mouthRadiusU) ** 2 + ((v - mouthV) / mouthRadiusV) ** 2 <= 1) continue;

    // The eyes sit at v = 0 by construction, at plus and minus half a unit.
    if ((Math.abs(u) - 0.5) ** 2 / (eyeRadiusU * eyeRadiusU) + (v / eyeRadiusV) ** 2 <= 1) continue;

    skinOnly[i] = 1;
  }

  const masks = {} as Record<RegionId, Uint8Array>;
  const areas = {} as Record<RegionId, number>;
  for (const id of REGION_IDS) {
    masks[id] = new Uint8Array(width * height);
    areas[id] = 0;
  }
  const all = new Uint8Array(width * height);
  let allArea = 0;

  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const i = y * width + x;
      if (skinOnly[i] !== 1) continue;
      const { u, v } = frame.toLocal(x, y);

      let inAny = false;
      for (const id of REGION_IDS) {
        const shape = REGION_SHAPES[id];
        const scale = shape.band === 'upper' ? frame.vScaleUp : frame.vScale;
        const vv = v / scale;
        const du = (u - shape.u) / shape.ru;
        const dv = (vv - shape.v) / shape.rv;
        if (du * du + dv * dv <= 1) {
          masks[id][i] = 1;
          areas[id] += 1;
          inAny = true;
        }
      }
      if (inAny) {
        all[i] = 1;
        allArea += 1;
      }
    }
  }

  return { frame, masks, areas, all, allArea };
}

/** Union of several regions, for the T-zone / U-zone comparisons. */
export function unionOf(map: RegionMap, ids: readonly RegionId[]): Uint8Array {
  const first = map.masks[ids[0] ?? 'forehead'];
  const out = new Uint8Array(first.length);
  for (const id of ids) {
    const mask = map.masks[id];
    for (let i = 0; i < out.length; i += 1) {
      if (mask[i] === 1) out[i] = 1;
    }
  }
  return out;
}

export function areaOf(mask: Uint8Array): number {
  let count = 0;
  for (let i = 0; i < mask.length; i += 1) count += mask[i] === 1 ? 1 : 0;
  return count;
}

/**
 * Whether a region has enough pixels to say anything about.
 *
 * Three-quarter profile shots lose a whole cheek, and a region with forty
 * surviving pixels will happily produce a confident number from noise. The
 * floor is relative to the face so it does not depend on capture resolution.
 */
export function regionUsable(map: RegionMap, id: RegionId): boolean {
  const expected = map.frame.unit * map.frame.unit;
  return map.areas[id] >= Math.max(24, expected * 0.05);
}

/** Which regions survived the frame, for the UI's honesty about coverage. */
export function usableRegions(map: RegionMap): RegionId[] {
  return REGION_IDS.filter((id) => regionUsable(map, id));
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}
