import { requireProfile } from "@/lib/auth/require";
import { removeLink } from "@/lib/data/social";
import { asErrorResponse, isUUID, json, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function DELETE(request: Request, context: { params: Promise<{ id: string }> }) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const { id } = await context.params;
    if (!isUUID(id)) throw new RequestError("not_found", 404);
    await removeLink(profile.id, id);
    return json({ ok: true });
  } catch (error) {
    return asErrorResponse(error);
  }
}
