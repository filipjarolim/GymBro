import { publicConfig } from "@/lib/metadata";

export const maxDuration = 15;

export async function GET() {
  return Response.json(publicConfig(), {
    headers: {
      "Cache-Control": "public, s-maxage=3600, stale-while-revalidate=86400",
    },
  });
}
