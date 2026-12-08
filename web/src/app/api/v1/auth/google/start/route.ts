import { isAuthConfigured } from "@/lib/auth/config";
import { googleAuthorizationURL } from "@/lib/auth/google";
import { randomNonce, signOAuthState } from "@/lib/auth/tokens";
import { json, notConfigured, readJSON, RequestError, asErrorResponse } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

/**
 * Browser GET hits this URL when someone opens it directly (or an old client
 * treated it as a page). Sign-in requires POST + PKCE from the GymBro apps.
 */
export async function GET(request: Request) {
  const accept = request.headers.get("accept") ?? "";
  const wantsHtml = accept.includes("text/html");
  if (!isAuthConfigured()) {
    if (wantsHtml) {
      return htmlPage(
        "Google sign-in isn’t configured yet",
        "Set GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET, DATABASE_URL, and SESSION_SECRET on the Vercel project, then try again from the GymBro app.",
        501,
      );
    }
    return notConfigured();
  }
  if (wantsHtml) {
    return htmlPage(
      "Open GymBro to continue",
      "This address starts Google sign-in for the GymBro iOS and Android apps. Tap Continue with Google in the app — opening this link in a browser alone can’t finish PKCE sign-in.",
      200,
    );
  }
  return json(
    {
      error: "method_not_allowed",
      message: "POST { codeChallenge } from the GymBro app to receive authorizationURL.",
    },
    405,
  );
}

export async function POST(request: Request) {
  try {
    if (!isAuthConfigured()) return notConfigured();
    const body = await readJSON(request);
    const challenge =
      body && typeof body === "object" && "codeChallenge" in body
        ? (body as { codeChallenge: unknown }).codeChallenge
        : null;
    if (typeof challenge !== "string" || !/^[A-Za-z0-9_-]{43,128}$/.test(challenge)) {
      throw new RequestError("invalid_body", 400);
    }
    const nonce = randomNonce();
    const state = signOAuthState({ challenge, nonce });
    return json({ authorizationURL: googleAuthorizationURL({ challenge, state, nonce }) });
  } catch (error) {
    return asErrorResponse(error);
  }
}

function htmlPage(title: string, body: string, status: number): Response {
  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${escapeHtml(title)} · GymBro</title>
  <style>
    :root { color-scheme: light dark; }
    body { font-family: system-ui, -apple-system, sans-serif; margin: 0; min-height: 100vh;
      display: grid; place-items: center; background: #f7f9f7; color: #1b4332; padding: 24px; }
    main { max-width: 28rem; }
    h1 { font-size: 1.5rem; margin: 0 0 0.75rem; }
    p { line-height: 1.5; color: #2d6a4f; margin: 0; }
  </style>
</head>
<body>
  <main>
    <h1>${escapeHtml(title)}</h1>
    <p>${escapeHtml(body)}</p>
  </main>
</body>
</html>`;
  return new Response(html, {
    status,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

function escapeHtml(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}
