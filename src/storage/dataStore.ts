/**
 * The storage contract used by the application domain.
 *
 * Implementations decide how bytes reach disk. The signed-in app uses an
 * account-scoped IndexedDB store.
 */
export interface DataStore {
  readonly isOpen: boolean;
  close(): void;
  put(collection: string, id: string, value: unknown): Promise<void>;
  get(collection: string, id: string): Promise<unknown>;
  list(collection: string): Promise<unknown[]>;
  delete(collection: string, id: string): Promise<void>;
  putBlob(id: string, bytes: Uint8Array, mimeType: string): Promise<void>;
  getBlob(id: string): Promise<{ bytes: Uint8Array; mimeType: string } | undefined>;
  deleteBlob(id: string): Promise<void>;
  countBlobs(): Promise<number>;
  clearData(): Promise<void>;
}
