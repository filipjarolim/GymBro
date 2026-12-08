import { createHash } from "node:crypto";
import { createRemoteJWKSet, jwtVerify } from "jose";
import { googleRedirectURI } from "./config";

const JWKS = createRemoteJWKSet(new URL("https://www.googleapis.com/oauth2/v3/certs"));

export type GoogleIdentity = {
  sub: string;
  email: string | null;
  name: string;
  picture: string | null;
};

export function googleAuthorizationURL(input: {
  challenge: string;
  state: string;
  nonce: string;
}): string {
  const clientID = process.env.GOOGLE_CLIENT_ID?.trim() ?? "";
  const url = new URL("https://accounts.google.com/o/oauth2/v2/auth");
  url.searchParams.set("client_id", clientID);
  url.searchParams.set("redirect_uri", googleRedirectURI());
  url.searchParams.set("response_type", "code");
  url.searchParams.set("scope", "openid email profile");
  url.searchParams.set("code_challenge", input.challenge);
  url.searchParams.set("code_challenge_method", "S256");
  url.searchParams.set("state", input.state);
  url.searchParams.set("nonce", input.nonce);
  url.searchParams.set("prompt", "select_account");
  return url.toString();
}

function challengeFor(verifier: string): string {
  return createHash("sha256").update(verifier).digest("base64url");
}

function verifiedEmail(payload: Record<string, unknown>): string | null {
  const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : "";
  if (!email) return null;
  const verified = payload.email_verified;
  if (verified !== true && verified !== "true") return null;
  return email;
}

export async function exchangeGoogleCode(input: {
  code: string;
  codeVerifier: string;
  expectedChallenge: string;
  expectedNonce: string;
}): Promise<GoogleIdentity> {
  if (challengeFor(input.codeVerifier) !== input.expectedChallenge) {
    throw new Error("pkce");
  }

  const clientID = process.env.GOOGLE_CLIENT_ID?.trim() ?? "";
  const clientSecret = process.env.GOOGLE_CLIENT_SECRET?.trim() ?? "";
  const body = new URLSearchParams({
    client_id: clientID,
    client_secret: clientSecret,
    code: input.code,
    code_verifier: input.codeVerifier,
    redirect_uri: googleRedirectURI(),
    grant_type: "authorization_code",
  });

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body,
  });
  if (!response.ok) {
    throw new Error("token");
  }
  const token = (await response.json()) as { id_token?: string };
  if (!token.id_token) throw new Error("token");

  const { payload } = await jwtVerify(token.id_token, JWKS, {
    issuer: ["https://accounts.google.com", "accounts.google.com"],
    audience: clientID,
  });
  if (payload.nonce !== input.expectedNonce) throw new Error("nonce");
  if (typeof payload.sub !== "string" || payload.sub.length === 0) throw new Error("subject");

  const record = payload as Record<string, unknown>;
  const email = verifiedEmail(record);
  const rawName = typeof record.name === "string" ? record.name.trim() : "";
  const name = rawName || email?.split("@")[0] || "Athlete";
  const picture = typeof record.picture === "string" ? record.picture : null;
  return { sub: payload.sub, email, name: name.slice(0, 80), picture };
}
