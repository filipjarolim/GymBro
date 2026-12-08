const REQUIRED = ["GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET", "DATABASE_URL"] as const;

/** Names of missing server settings. Values are never included. */
export function authMissing(): string[] {
  const missing: string[] = [];
  for (const key of REQUIRED) {
    if (!process.env[key]?.trim()) missing.push(key);
  }
  const secret = process.env.SESSION_SECRET?.trim() ?? "";
  if (secret.length < 32) missing.push("SESSION_SECRET");
  return missing;
}

export function isAuthConfigured(): boolean {
  return authMissing().length === 0;
}

export function appOrigin(): string {
  const configured = process.env.APP_ORIGIN?.trim().replace(/\/$/, "");
  return configured || "https://web-one-opal-24.vercel.app";
}

export function googleRedirectURI(): string {
  return `${appOrigin()}/api/v1/auth/google/callback`;
}

export function sessionSecret(): string {
  const secret = process.env.SESSION_SECRET?.trim() ?? "";
  if (secret.length < 32) {
    throw new Error("SESSION_SECRET is not configured");
  }
  return secret;
}
