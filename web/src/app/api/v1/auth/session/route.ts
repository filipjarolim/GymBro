import { isAuthConfigured } from "@/lib/auth/config";
import { readSession } from "@/lib/auth/tokens";
import { findUserById } from "@/lib/data/profile";
import { asErrorResponse, bearer, json, notConfigured } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request) {
  try {
    if (!isAuthConfigured()) return notConfigured();
    const token = bearer(request);
    if (!token) return json({ authenticated: false });
    const userId = readSession(token);
    if (!userId) return json({ authenticated: false });
    const user = await findUserById(userId);
    if (!user) return json({ authenticated: false });
    return json({ authenticated: true, user });
  } catch (error) {
    return asErrorResponse(error);
  }
}
