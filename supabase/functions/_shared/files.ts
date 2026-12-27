// Files of a family that was just deleted (migration 0017). Used by
// leave-family and delete-account. Never logs a path: it holds user ids.

export interface FileRow {
  bucket_id: string;
  name: string;
}

export interface FileStore {
  /** Files under a family that no longer exists; empty while it does. */
  filesOfDeletedFamily(spaceId: string): Promise<FileRow[]>;
  remove(bucket: string, names: string[]): Promise<void>;
}

/** Removes the files, at most 1000 per call (the Storage API's limit). */
export async function removeFiles(store: FileStore, files: FileRow[]): Promise<void> {
  const byBucket = new Map<string, string[]>();
  for (const f of files) byBucket.set(f.bucket_id, [...(byBucket.get(f.bucket_id) ?? []), f.name]);
  for (const [bucket, names] of byBucket) {
    for (let i = 0; i < names.length; i += 1000) {
      await store.remove(bucket, names.slice(i, i + 1000));
    }
  }
}

/**
 * The rows are already gone, so a failure here can't be undone or retried by
 * the member: it is logged, and `orphan_media()` (0014) still lists the files.
 */
export async function cleanDeletedFamily(store: FileStore, spaceId: string): Promise<boolean> {
  try {
    // A list answer holds at most 1000 rows, so ask until nothing is left.
    for (let round = 0; round < 50; round++) {
      const files = await store.filesOfDeletedFamily(spaceId);
      if (files.length === 0) return true;
      await removeFiles(store, files);
    }
  } catch {
    // Reported below.
  }
  console.error("files of a deleted family were left behind (see orphan_media)");
  return false;
}
