import { readOAuthState } from "@/lib/auth/tokens";
import { appRedirect } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export function GET(request: Request) {
  try {
    const url = new URL(request.url);
    const oauthError = url.searchParams.get("error");
    if (oauthError) {
      return appRedirect({ error: oauthError === "access_denied" ? "access_denied" : "google_error" });
    }
    const code = url.searchParams.get("code") ?? "";
    const state = url.searchParams.get("state") ?? "";
    if (!code || code.length > 2048 || !readOAuthState(state)) {
      return appRedirect({ error: "invalid_state" });
    }
    return appRedirect({ code, state });
  } catch {
    return appRedirect({ error: "invalid_state" });
  }
}
