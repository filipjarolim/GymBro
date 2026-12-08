import { requireProfile } from "@/lib/auth/require";
import { createInvite } from "@/lib/data/social";
import { asErrorResponse, json } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function POST(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const invite = await createInvite(profile.id, profile.isTrainer);
    return json({ invite });
  } catch (error) {
    return asErrorResponse(error);
  }
}
