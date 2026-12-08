import { requireProfile } from "@/lib/auth/require";
import { listActivities, shareActivity } from "@/lib/data/social";
import { asErrorResponse, json, readJSON } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    return json({ activities: await listActivities(profile.id) });
  } catch (error) {
    return asErrorResponse(error);
  }
}

export async function POST(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const activity = await shareActivity(profile.id, await readJSON(request));
    return json({ activity });
  } catch (error) {
    return asErrorResponse(error);
  }
}
