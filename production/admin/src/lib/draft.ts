// Keeps what a reviewer has typed (reasons, notes, amounts) in sessionStorage,
// so an expired session or a sign-in redirect does not lose it. Drafts are per
// tab, keyed by screen + record, and cleared once the action succeeds.
import { useCallback, useEffect, useState } from 'react';

const PREFIX = 'shehnat.admin.draft.';

export function useDraft(key: string, initial = ''): [string, (v: string) => void, () => void] {
  const storageKey = PREFIX + key;
  const [value, setValue] = useState<string>(() => sessionStorage.getItem(storageKey) ?? initial);

  useEffect(() => {
    if (value === initial) sessionStorage.removeItem(storageKey);
    else sessionStorage.setItem(storageKey, value);
  }, [storageKey, value, initial]);

  const clear = useCallback(() => {
    sessionStorage.removeItem(storageKey);
    setValue(initial);
  }, [storageKey, initial]);

  return [value, setValue, clear];
}

// Clears drafts whose key starts with `keyPrefix` (e.g. every field of one review).
export function clearDrafts(keyPrefix: string): void {
  for (let i = sessionStorage.length - 1; i >= 0; i--) {
    const k = sessionStorage.key(i);
    if (k?.startsWith(PREFIX + keyPrefix)) sessionStorage.removeItem(k);
  }
}

// Called on sign-out so drafts never outlive the reviewer's session on a shared machine.
export function clearAllDrafts(): void {
  for (let i = sessionStorage.length - 1; i >= 0; i--) {
    const k = sessionStorage.key(i);
    if (k?.startsWith(PREFIX)) sessionStorage.removeItem(k);
  }
}
