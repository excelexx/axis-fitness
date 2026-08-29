/**
 * Browser-side image plumbing: camera frame or picked file in, raster and
 * encoded bytes out.
 *
 * Everything here goes through a canvas, which has a useful side effect: the
 * re-encoded image carries none of the original's metadata. A photo picked from
 * a camera roll normally arrives with EXIF attached — timestamps, device
 * identifiers and, very often, GPS coordinates of the room it was taken in.
 * None of that survives this path, so it is never stored, even encrypted.
 */

import type { Raster } from '../analysis/pixels';

/** Longest edge kept on disk. Enough to measure from, small enough to store daily. */
export const STORED_MAX_EDGE = 1280;
/** Longest edge used for measurement — the analysis downscales further anyway. */
export const ANALYSIS_MAX_EDGE = 640;

export class ImageDecodeError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ImageDecodeError';
  }
}

function drawToCanvas(
  source: CanvasImageSource,
  sourceWidth: number,
  sourceHeight: number,
  maxEdge: number,
): HTMLCanvasElement {
  const scale = Math.min(1, maxEdge / Math.max(sourceWidth, sourceHeight));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(sourceWidth * scale));
  canvas.height = Math.max(1, Math.round(sourceHeight * scale));
  const context = canvas.getContext('2d', { willReadFrequently: true });
  if (!context) throw new ImageDecodeError('This browser would not give us a canvas.');
  context.drawImage(source, 0, 0, canvas.width, canvas.height);
  return canvas;
}

function toRaster(canvas: HTMLCanvasElement): Raster {
  const context = canvas.getContext('2d', { willReadFrequently: true });
  if (!context) throw new ImageDecodeError('This browser would not give us a canvas.');
  const imageData = context.getImageData(0, 0, canvas.width, canvas.height);
  return { width: imageData.width, height: imageData.height, data: imageData.data };
}

export function rasterFromVideo(video: HTMLVideoElement, maxEdge = ANALYSIS_MAX_EDGE): Raster {
  if (video.videoWidth === 0 || video.videoHeight === 0) {
    throw new ImageDecodeError('The camera has not produced a frame yet.');
  }
  return toRaster(drawToCanvas(video, video.videoWidth, video.videoHeight, maxEdge));
}

export async function encodeFromVideo(
  video: HTMLVideoElement,
  maxEdge = STORED_MAX_EDGE,
): Promise<{ bytes: Uint8Array; mimeType: string }> {
  const canvas = drawToCanvas(video, video.videoWidth, video.videoHeight, maxEdge);
  return encodeCanvas(canvas);
}

/** Decodes a picked file. Rejects anything that is not an image the browser can read. */
export async function rasterFromFile(
  file: File,
  maxEdge = ANALYSIS_MAX_EDGE,
): Promise<{ raster: Raster; encoded: Uint8Array; mimeType: string }> {
  if (!file.type.startsWith('image/')) {
    throw new ImageDecodeError('That file is not an image.');
  }
  // 40 MB is far beyond any phone photo and keeps a hostile file from
  // exhausting memory before the decoder ever sees it.
  if (file.size > 40 * 1024 * 1024) {
    throw new ImageDecodeError('That image is too large.');
  }

  const bitmap = await createImageBitmap(file).catch(() => {
    throw new ImageDecodeError('That image could not be decoded.');
  });
  try {
    const raster = toRaster(drawToCanvas(bitmap, bitmap.width, bitmap.height, maxEdge));
    const stored = drawToCanvas(bitmap, bitmap.width, bitmap.height, STORED_MAX_EDGE);
    const { bytes, mimeType } = await encodeCanvas(stored);
    return { raster, encoded: bytes, mimeType };
  } finally {
    bitmap.close();
  }
}

/**
 * Decodes already-stored bytes back to pixels.
 *
 * Needed to compare a new capture against the stored baseline before deciding
 * whether the pair is worth judging — the baseline only exists as encrypted
 * bytes by then, not as a File.
 */
export async function rasterFromBytes(
  bytes: Uint8Array,
  mimeType: string,
  maxEdge = ANALYSIS_MAX_EDGE,
): Promise<Raster> {
  const blob = new Blob([bytes as unknown as BlobPart], { type: mimeType });
  const bitmap = await createImageBitmap(blob).catch(() => {
    throw new ImageDecodeError('A stored image could not be decoded.');
  });
  try {
    return toRaster(drawToCanvas(bitmap, bitmap.width, bitmap.height, maxEdge));
  } finally {
    bitmap.close();
  }
}

async function encodeCanvas(
  canvas: HTMLCanvasElement,
): Promise<{ bytes: Uint8Array; mimeType: string }> {
  const blob = await new Promise<Blob | null>((resolve) => {
    canvas.toBlob(resolve, 'image/webp', 0.82);
  });
  if (!blob) throw new ImageDecodeError('The frame could not be encoded.');
  return { bytes: new Uint8Array(await blob.arrayBuffer()), mimeType: blob.type || 'image/webp' };
}

/** An object URL for stored bytes. The caller must revoke it. */
export function objectUrlFor(bytes: Uint8Array, mimeType: string): string {
  return URL.createObjectURL(new Blob([bytes as unknown as BlobPart], { type: mimeType }));
}
