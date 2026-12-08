import { isAuthConfigured } from "./config";
import { readSession } from "./tokens";
import { findUserById, type Profile } from "../data/profile";
import { bearer, notConfigured, unauthorized } from "../http";

export async function requireProfile(request: Request): Promise<Profile | Response> {
  if (!isAuthConfigured()) return notConfigured();
  const token = bearer(request);
  if (!token) return unauthorized();
  const userId = readSession(token);
  if (!userId) return unauthorized();
  const profile = await findUserById(userId);
  if (!profile) return unauthorized();
  return profile;
}
