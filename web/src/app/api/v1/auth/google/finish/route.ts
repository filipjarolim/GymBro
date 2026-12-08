import { isAuthConfigured } from "@/lib/auth/config";
import { exchangeGoogleCode } from "@/lib/auth/google";
import { readOAuthState, signSession } from "@/lib/auth/tokens";
import { upsertGoogleUser } from "@/lib/data/profile";
import { asErrorResponse, json, notConfigured, readJSON, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function POST(request: Request) {
  try {
    if (!isAuthConfigured()) return notConfigured();
    const body = await readJSON(request);
    if (!body || typeof body !== "object") throw new RequestError("invalid_body", 400);
    const record = body as Record<string, unknown>;
    const code = record.code;
    const codeVerifier = record.codeVerifier;
    const state = record.state;
    if (
      typeof code !== "string" ||
      typeof codeVerifier !== "string" ||
      typeof state !== "string" ||
      code.length > 2048 ||
      !/^[A-Za-z0-9_-]{43,128}$/.test(codeVerifier)
    ) {
      throw new RequestError("invalid_body", 400);
    }
    const oauth = readOAuthState(state);
    if (!oauth) throw new RequestError("invalid_state", 400);

    let identity;
    try {
      identity = await exchangeGoogleCode({
        code,
        codeVerifier,
        expectedChallenge: oauth.challenge,
        expectedNonce: oauth.nonce,
      });
    } catch {
      return json({ error: "google_exchange_failed" }, 401);
    }
    const user = await upsertGoogleUser(identity);
    return json({ token: signSession(user.id), user });
  } catch (error) {
    return asErrorResponse(error);
  }
}
