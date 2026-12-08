import { requireProfile } from "@/lib/auth/require";
import { redeemInvite } from "@/lib/data/social";
import { asErrorResponse, json, readJSON, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function POST(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const body = await readJSON(request);
    const code =
      body && typeof body === "object" && "code" in body ? (body as { code: unknown }).code : null;
    if (typeof code !== "string") throw new RequestError("invalid_body", 400);
    const trainer = await redeemInvite(profile.id, code);
    return json({ trainer });
  } catch (error) {
    return asErrorResponse(error);
  }
}
