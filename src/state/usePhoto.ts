import { useEffect, useState } from 'react';
import { objectUrlFor } from '../media/image';
import { useAppActions } from './store';

/**
 * Reads one stored photograph and hands back an object URL for it.
 *
 * The URL is revoked when the component unmounts or the id changes, so a
 * local frame never outlives the screen showing it. Object URLs are
 * same-origin blobs — nothing about this makes the image reachable from
 * anywhere else.
 */
export function usePhoto(blobId: string | undefined): string | undefined {
  const actions = useAppActions();
  const [url, setUrl] = useState<string | undefined>(undefined);

  useEffect(() => {
    if (!blobId) {
      setUrl(undefined);
      return;
    }
    let revoked = false;
    let created: string | undefined;

    void (async () => {
      const store = actions.store();
      if (!store?.isOpen) return;
      const stored = await store.getBlob(blobId).catch(() => undefined);
      if (!stored || revoked) return;
      created = objectUrlFor(stored.bytes, stored.mimeType);
      setUrl(created);
    })();

    return () => {
      revoked = true;
      if (created) URL.revokeObjectURL(created);
      setUrl(undefined);
    };
  }, [blobId, actions]);

  return url;
}
