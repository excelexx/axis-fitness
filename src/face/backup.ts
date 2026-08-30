/**
 * Getting the history out, and back in again.
 *
 * The record lives in one browser's IndexedDB with no server copy. Persistence
 * can be refused — it is refused by default on a fresh origin — so the app
 * tells at-risk users to export, and this is the export it was promising.
 *
 * Restore is not optional here. A backup that cannot be read back is a museum
 * piece, and the failure it is meant to survive (storage cleared, browser
 * reset, new device) is exactly the one where you need to put it back.
 *
 * The file is plain JSON with photographs base64-embedded, NOT encrypted. That
 * is a deliberate trade and the UI says so: an encrypted export is only
 * readable by this app, whereas a plain one can be opened, inspected, moved to
 * a backup drive, or salvaged by hand if this app ever stops existing. It also
 * means the file contains photographs of the user's face in the clear, which
 * is why the copy around the button has to be blunt about where it lands.
 */

import type { DataStore } from '../storage/dataStore';
import {
  FACE_COLLECTION,
  FACE_TARGET_COLLECTION,
  listCheckIns,
  listTargets,
  saveCheckIn,
  saveTarget,
  type FaceCheckIn,
  type FaceTarget,
} from './store';

/** Bumped only on a breaking change; `importBackup` refuses what it cannot read. */
export const BACKUP_VERSION = 1;

export interface BackupPhoto {
  readonly blobId: string;
  readonly mimeType: string;
  /** Base64, no data-URL prefix. */
  readonly data: string;
}

export interface Backup {
  readonly kind: 'axis-face-backup';
  readonly version: number;
  readonly exportedAt: number;
  readonly targets: readonly FaceTarget[];
  readonly checkIns: readonly FaceCheckIn[];
  readonly photos: readonly BackupPhoto[];
}

export interface ImportResult {
  readonly targets: number;
  readonly checkIns: number;
  readonly photos: number;
  /** Records already present, left untouched. */
  readonly skipped: number;
}

export class BackupFormatError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'BackupFormatError';
  }
}

export function toBase64(bytes: Uint8Array): string {
  let binary = '';
  // Chunked: spreading a multi-megabyte array into fromCharCode blows the stack.
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

export function fromBase64(value: string): Uint8Array {
  const binary = atob(value);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

export async function buildBackup(vault: DataStore, now = Date.now()): Promise<Backup> {
  const targets = await listTargets(vault);
  const checkIns: FaceCheckIn[] = [];
  const photos: BackupPhoto[] = [];

  for (const target of targets) {
    for (const checkIn of await listCheckIns(vault, target.id)) {
      checkIns.push(checkIn);
      const stored = await vault.getBlob(checkIn.blobId).catch(() => undefined);
      // A record whose photograph is missing is still worth exporting: the
      // dates and verdicts are the history, and dropping the row would lose
      // more than the missing image already has.
      if (stored) {
        photos.push({
          blobId: checkIn.blobId,
          mimeType: stored.mimeType,
          data: toBase64(stored.bytes),
        });
      }
    }
  }

  return {
    kind: 'axis-face-backup',
    version: BACKUP_VERSION,
    exportedAt: now,
    targets,
    checkIns,
    photos,
  };
}

export function parseBackup(text: string): Backup {
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    throw new BackupFormatError('That file is not a backup — it is not valid JSON.');
  }
  if (typeof raw !== 'object' || raw === null) {
    throw new BackupFormatError('That file is not an Axis backup.');
  }
  const backup = raw as Partial<Backup>;
  if (backup.kind !== 'axis-face-backup') {
    throw new BackupFormatError('That file is not an Axis backup.');
  }
  if (backup.version !== BACKUP_VERSION) {
    // Refuse rather than guess: a half-understood restore could overwrite a
    // good history with a mangled one.
    throw new BackupFormatError(
      `That backup was made by a different version of Axis (${String(backup.version)}).`,
    );
  }
  if (!Array.isArray(backup.targets) || !Array.isArray(backup.checkIns)) {
    throw new BackupFormatError('That backup is missing its history.');
  }
  return {
    kind: 'axis-face-backup',
    version: BACKUP_VERSION,
    exportedAt: typeof backup.exportedAt === 'number' ? backup.exportedAt : 0,
    targets: backup.targets,
    checkIns: backup.checkIns,
    photos: Array.isArray(backup.photos) ? backup.photos : [],
  };
}

/**
 * Merges a backup into the signed-in account store.
 *
 * Additive on purpose. Restoring must never be able to destroy a history that
 * is already here — someone importing an old file into a live app should gain
 * what they lost, not lose what they have. Anything already present by id is
 * left exactly as it is.
 */
export async function importBackup(vault: DataStore, backup: Backup): Promise<ImportResult> {
  const existingTargets = new Set((await listTargets(vault)).map((t) => t.id));
  let targets = 0;
  let checkIns = 0;
  let photos = 0;
  let skipped = 0;

  for (const target of backup.targets) {
    if (existingTargets.has(target.id)) {
      skipped += 1;
      continue;
    }
    await saveTarget(vault, target);
    targets += 1;
  }

  const photoByBlob = new Map(backup.photos.map((p) => [p.blobId, p]));

  for (const checkIn of backup.checkIns) {
    const already = await vault.get(FACE_COLLECTION, checkIn.id).catch(() => undefined);
    if (already !== undefined) {
      skipped += 1;
      continue;
    }
    // Photograph first: a record pointing at a missing blob renders as a
    // broken check-in forever, whereas an orphan blob is invisible.
    const photo = photoByBlob.get(checkIn.blobId);
    if (photo) {
      await vault.putBlob(checkIn.blobId, fromBase64(photo.data), photo.mimeType);
      photos += 1;
    }
    await saveCheckIn(vault, checkIn);
    checkIns += 1;
  }

  return { targets, checkIns, photos, skipped };
}

/** Filename that sorts chronologically and says what it is. */
export function backupFilename(now = Date.now()): string {
  const stamp = new Date(now).toISOString().slice(0, 10);
  return `axis-backup-${stamp}.json`;
}

/** Exported for tests that need the collection name without importing store. */
export const BACKUP_COLLECTIONS = [FACE_TARGET_COLLECTION, FACE_COLLECTION] as const;
