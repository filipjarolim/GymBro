import { authMissing } from "./auth/config";

export function json(data: unknown, status = 200): Response {
  return Response.json(data, {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}

export function notConfigured(): Response {
  // Never expose which env vars are missing — that leaks infra to clients.
  const missingCount = authMissing().length;
  if (missingCount > 0) {
    console.error("auth not_configured", { missingCount });
  }
  return json(
    {
      error: "not_configured",
      status: "not_configured",
      authenticated: false,
    },
    501,
  );
}

export function unauthorized(): Response {
  return json({ error: "unauthorized", authenticated: false }, 401);
}

export class RequestError extends Error {
  constructor(
    readonly code: string,
    readonly status: number,
  ) {
    super(code);
  }
}

export function asErrorResponse(error: unknown): Response {
  if (error instanceof RequestError) return json({ error: error.code }, error.status);
  const code =
    error && typeof error === "object" && "code" in error ? String((error as { code: unknown }).code) : "";
  console.error("request failed", code || "unexpected");
  if (code === "ECONNREFUSED" || code === "ENOTFOUND" || code === "28P01" || code === "3D000") {
    return json({ error: "database_unavailable" }, 503);
  }
  return json({ error: "server_error" }, 500);
}

export async function readJSON(request: Request): Promise<unknown> {
  try {
    return await request.json();
  } catch {
    throw new RequestError("invalid_body", 400);
  }
}

export function bearer(request: Request): string | null {
  const header = request.headers.get("authorization") ?? "";
  const match = /^Bearer\s+(\S+)$/i.exec(header);
  return match?.[1] ?? null;
}

export function isUUID(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

export function appRedirect(params: Record<string, string>): Response {
  const url = new URL("gymbro://auth");
  for (const [key, value] of Object.entries(params)) url.searchParams.set(key, value);
  return new Response(null, {
    status: 302,
    headers: {
      Location: url.toString(),
      "Cache-Control": "no-store",
    },
  });
}
