import { requireProfile } from "@/lib/auth/require";
import { listMessages, postMessage } from "@/lib/data/social";
import { asErrorResponse, isUUID, json, readJSON, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request, context: { params: Promise<{ id: string }> }) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const { id } = await context.params;
    if (!isUUID(id)) throw new RequestError("not_found", 404);
    const messages = await listMessages(profile.id, id);
    if (!messages) throw new RequestError("not_found", 404);
    return json({ messages });
  } catch (error) {
    return asErrorResponse(error);
  }
}

export async function POST(request: Request, context: { params: Promise<{ id: string }> }) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const { id } = await context.params;
    if (!isUUID(id)) throw new RequestError("not_found", 404);
    const body = await readJSON(request);
    const text =
      body && typeof body === "object" && "body" in body ? (body as { body: unknown }).body : null;
    const message = await postMessage(profile.id, id, text);
    return json({ message });
  } catch (error) {
    return asErrorResponse(error);
  }
}
