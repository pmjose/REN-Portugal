// The gate's access code. It is checked in the browser, so it screens casual visitors to the public page rather than
// protecting anything: the published bundle can be read by anyone who looks for it.
const CODE = 'Snow2026';
/** sessionStorage flag: one unlock lasts as long as the browser tab. */
const KEY = 'ren-snow.unlocked';

// Storage can be blocked (private modes, embedded frames); the unlock then holds until the page reloads.
let unlockedHere = false;

export function isUnlocked(): boolean {
  if (unlockedHere) return true;
  try { return sessionStorage.getItem(KEY) === '1'; } catch { return false; }
}

/** Unlocks the page when the code matches (case-sensitive, surrounding spaces ignored). */
export function unlock(code: string): boolean {
  if (code.trim() !== CODE) return false;
  unlockedHere = true;
  try { sessionStorage.setItem(KEY, '1'); } catch { /* blocked: unlocked for this page load only */ }
  return true;
}

/** Locks the page again, so the opening can be replayed. */
export function lock(): void {
  unlockedHere = false;
  try { sessionStorage.removeItem(KEY); } catch { /* nothing stored */ }
}
