import { requireProfile } from "@/lib/auth/require";
import { listActivities, listConversations, socialOverview } from "@/lib/data/social";
import { asErrorResponse, json } from "@/lib/http";

export const runtime = "nodejs";
export const maxDuration = 15;

export async function GET(request: Request) {
  try {
    const profile = await requireProfile(request);
    if (profile instanceof Response) return profile;
    const [overview, activities, conversations] = await Promise.all([
      socialOverview(profile.id),
      listActivities(profile.id),
      listConversations(profile.id),
    ]);
    return json({
      user: profile,
      trainers: overview.trainers,
      clients: overview.clients,
      invite: profile.isTrainer ? overview.invite : null,
      activities,
      conversations,
    });
  } catch (error) {
    return asErrorResponse(error);
  }
}
