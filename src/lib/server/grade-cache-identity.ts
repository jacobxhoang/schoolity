import { createHash } from "node:crypto";

// A one-way namespace, never the cookie that authenticates the account.
// A saved sign-in keeps its namespace when the district session renews.
export function gradeCacheIdentity(
  sessionID: string | undefined,
  rememberKey?: string,
) {
  const source = rememberKey
    ? "schoolity:remembered-cache:v1:" + rememberKey
    : sessionID
      ? "schoolity:grade-cache:v1:" + sessionID
      : null;
  return source ? createHash("sha256").update(source).digest("hex") : null;
}
