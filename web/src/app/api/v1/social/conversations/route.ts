import { requireProfile } from "@/lib/auth/require";
import { listConversations, openConversation } from "@/lib/data/social";
import { asErrorResponse, isUUID, json, readJSON, RequestError } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    return json({ conversations: await listConversations(profile.id) });
  } catch (error) {
    return asErrorResponse(error);
  }
}

export async function POST(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const body = await readJSON(request);
    const userId =
      body && typeof body === "object" && "userId" in body ? (body as { userId: unknown }).userId : null;
    if (typeof userId !== "string" || !isUUID(userId)) throw new RequestError("invalid_body", 400);
    const conversation = await openConversation(profile.id, userId);
    return json({ conversation });
  } catch (error) {
    return asErrorResponse(error);
  }
}
