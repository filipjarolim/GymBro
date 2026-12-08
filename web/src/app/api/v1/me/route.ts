import { requireProfile } from "@/lib/auth/require";
import { deleteUser, updateProfile } from "@/lib/data/profile";
import { resolveEntitlements } from "@/lib/entitlements/resolve";
import { asErrorResponse, json, readJSON, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const entitlements = await resolveEntitlements(profile.id);
    return json({
      user: profile,
      subscription: {
        tier: entitlements.tier,
        expiresAt: entitlements.expiresAt,
        source: entitlements.source,
      },
    });
  } catch (error) {
    return asErrorResponse(error);
  }
}

export async function PATCH(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const body = await readJSON(request);
    if (!body || typeof body !== "object") throw new RequestError("invalid_body", 400);
    const record = body as Record<string, unknown>;
    const patch: { displayName?: string; isTrainer?: boolean } = {};
    if ("displayName" in record) {
      if (typeof record.displayName !== "string") throw new RequestError("invalid_body", 400);
      patch.displayName = record.displayName;
    }
    if ("isTrainer" in record) {
      if (typeof record.isTrainer !== "boolean") throw new RequestError("invalid_body", 400);
      patch.isTrainer = record.isTrainer;
    }
    if (!("displayName" in patch) && !("isTrainer" in patch)) {
      throw new RequestError("invalid_body", 400);
    }
    const user = await updateProfile(profile.id, patch);
    return json({ user });
  } catch (error) {
    return asErrorResponse(error);
  }
}

export async function DELETE(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    await deleteUser(profile.id);
    return json({ ok: true });
  } catch (error) {
    return asErrorResponse(error);
  }
}
