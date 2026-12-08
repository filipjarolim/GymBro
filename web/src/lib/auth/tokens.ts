import { createHmac, randomBytes, timingSafeEqual } from "node:crypto";
import { sessionSecret } from "./config";

const SESSION_TTL_SECONDS = 60 * 60 * 24 * 30;

type TokenPayload = Record<string, unknown> & { typ: string; exp: number };

function encode(value: unknown): string {
  return Buffer.from(JSON.stringify(value), "utf8").toString("base64url");
}

function decode(value: string): unknown {
  return JSON.parse(Buffer.from(value, "base64url").toString("utf8"));
}

function sign(body: string): string {
  return createHmac("sha256", sessionSecret()).update(body).digest("base64url");
}

function signaturesMatch(actual: string, expected: string): boolean {
  const left = Buffer.from(actual);
  const right = Buffer.from(expected);
  if (left.length !== right.length) return false;
  return timingSafeEqual(left, right);
}

function readToken(token: string, typ: string): TokenPayload | null {
  const dot = token.indexOf(".");
  if (dot <= 0) return null;
  const body = token.slice(0, dot);
  const signature = token.slice(dot + 1);
  if (!signature || !signaturesMatch(signature, sign(body))) return null;
  let payload: unknown;
  try {
    payload = decode(body);
  } catch {
    return null;
  }
  if (!payload || typeof payload !== "object") return null;
  const record = payload as TokenPayload;
  if (record.typ !== typ || typeof record.exp !== "number") return null;
  if (record.exp < Math.floor(Date.now() / 1000)) return null;
  return record;
}

function issue(payload: TokenPayload): string {
  const body = encode(payload);
  return `${body}.${sign(body)}`;
}

export function randomNonce(): string {
  return randomBytes(16).toString("base64url");
}

export function signOAuthState(input: { challenge: string; nonce: string }): string {
  return issue({
    typ: "oauth",
    challenge: input.challenge,
    nonce: input.nonce,
    exp: Math.floor(Date.now() / 1000) + 10 * 60,
  });
}

export function readOAuthState(token: string): { challenge: string; nonce: string } | null {
  const payload = readToken(token, "oauth");
  if (!payload) return null;
  if (typeof payload.challenge !== "string" || typeof payload.nonce !== "string") return null;
  return { challenge: payload.challenge, nonce: payload.nonce };
}

export function signSession(userId: string): string {
  return issue({
    typ: "session",
    sub: userId,
    exp: Math.floor(Date.now() / 1000) + SESSION_TTL_SECONDS,
  });
}

export function readSession(token: string): string | null {
  const payload = readToken(token, "session");
  if (!payload || typeof payload.sub !== "string") return null;
  return payload.sub;
}
