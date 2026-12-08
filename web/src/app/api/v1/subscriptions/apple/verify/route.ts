import { asErrorResponse, json, readJSON, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

function appleConfigured(): boolean {
  return Boolean(
    process.env.APPLE_IAP_ISSUER_ID?.trim() &&
      process.env.APPLE_IAP_KEY_ID?.trim() &&
      process.env.APPLE_IAP_PRIVATE_KEY?.trim(),
  );
}

/**
 * StoreKit 2 transaction verification stub.
 * Returns not_configured until Apple IAP env vars are set.
 */
export async function POST(request: Request) {
  try {
    if (!appleConfigured()) {
      return json(
        {
          error: "not_configured",
          status: "not_configured",
          missing: ["APPLE_IAP_ISSUER_ID", "APPLE_IAP_KEY_ID", "APPLE_IAP_PRIVATE_KEY"].filter(
            (key) => !process.env[key]?.trim(),
          ),
        },
        501,
      );
    }

    const body = await readJSON(request);
    if (!body || typeof body !== "object") throw new RequestError("invalid_body", 400);
    const signedTransactionInfo = (body as Record<string, unknown>).signedTransactionInfo;
    if (typeof signedTransactionInfo !== "string" || !signedTransactionInfo) {
      throw new RequestError("invalid_body", 400);
    }

    // Real App Store Server API verification lands here.
    throw new RequestError("not_implemented", 501);
  } catch (error) {
    return asErrorResponse(error);
  }
}
