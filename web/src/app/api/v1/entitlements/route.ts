import { resolveEntitlements } from "@/lib/entitlements/resolve";
import { optionalUserId } from "@/lib/entitlements/optionalSession";
import { asErrorResponse, json } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request) {
  try {
    const userId = await optionalUserId(request);
    const snapshot = await resolveEntitlements(userId);
    return json(snapshot);
  } catch (error) {
    return asErrorResponse(error);
  }
}
