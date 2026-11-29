const KEY = "schoolity.student-name.v1";
const MAX_AGE = 7 * 86400000;
type Storage = Pick<globalThis.Storage, "getItem" | "setItem" | "removeItem">;

export function clearStudentName(storage: Storage) {
  try {
    storage.removeItem(KEY);
  } catch {
    /* Storage may be disabled. */
  }
}

export function readStudentName(
  storage: Storage,
  identity: string | null,
  now = Date.now(),
): string {
  try {
    const entry = JSON.parse(storage.getItem(KEY) ?? "null");
    if (
      identity &&
      entry?.identity === identity &&
      typeof entry.name === "string" &&
      entry.name.trim() &&
      Number.isFinite(entry.savedAt) &&
      entry.savedAt <= now &&
      now - entry.savedAt <= MAX_AGE
    )
      return entry.name;
  } catch {
    /* A damaged or unavailable cache falls back to the district profile. */
  }
  clearStudentName(storage);
  return "";
}

export function saveStudentName(
  storage: Storage,
  identity: string | null,
  name: string,
  savedAt = Date.now(),
) {
  if (!identity || !name.trim()) return;
  try {
    storage.setItem(KEY, JSON.stringify({ identity, name, savedAt }));
  } catch {
    /* The live name can still be displayed. */
  }
}
