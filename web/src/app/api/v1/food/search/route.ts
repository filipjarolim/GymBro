import { searchUSDA } from "@/lib/food/usda";

export const maxDuration = 15;

export async function GET(request: Request) {
  const query = new URL(request.url).searchParams.get("q")?.trim() ?? "";
  if (query.length < 2 || query.length > 80) {
    return Response.json({ error: "invalid_query" }, { status: 400 });
  }

  const apiKey = process.env.USDA_FDC_API_KEY?.trim();
  if (!apiKey) {
    return Response.json(
      { status: "not_configured", foods: [] },
      { headers: { "Cache-Control": "no-store" } },
    );
  }

  try {
    const foods = await searchUSDA(query, apiKey);
    return Response.json(
      { status: "ok", foods },
      { headers: { "Cache-Control": "public, s-maxage=300, stale-while-revalidate=86400" } },
    );
  } catch {
    return Response.json({ status: "unavailable", foods: [] }, { status: 200 });
  }
}
