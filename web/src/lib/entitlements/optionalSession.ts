import { isAuthConfigured } from "../auth/config";
import { readSession } from "../auth/tokens";
import { findUserById } from "../data/profile";
import { bearer } from "../http";

/** Best-effort session — entitlements work for anonymous devices too. */
export async function optionalUserId(request: Request): Promise<string | null> {
  if (!isAuthConfigured()) return null;
  const token = bearer(request);
  if (!token) return null;
  const userId = readSession(token);
  if (!userId) return null;
  const profile = await findUserById(userId);
  return profile?.id ?? null;
}
