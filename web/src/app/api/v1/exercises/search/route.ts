import { dedupeExercises, pickEnglishName, rankExercises } from "@/lib/exerciseCatalog";

export const maxDuration = 15;

const WGER = "https://wger.de/api/v2/exerciseinfo/";

type WgerExercise = {
  id: number;
  uuid?: string;
  category?: { name?: string };
  muscles?: Array<{ id: number; name_en?: string }>;
  muscles_secondary?: Array<{ id: number; name_en?: string }>;
  translations?: Array<{ language?: number; name?: string; description?: string }>;
};

const WGER_MUSCLE: Record<number, string> = {
  1: "biceps",
  2: "shoulders",
  3: "shoulders",
  4: "chest",
  5: "triceps",
  6: "abs",
  7: "calves",
  8: "glutes",
  9: "traps",
  10: "quads",
  11: "hamstrings",
  12: "lats",
  13: "biceps",
  14: "obliques",
  15: "calves",
};

function muscleGroups(exercise: WgerExercise): string[] {
  const ids = [
    ...(exercise.muscles ?? []).map((m) => m.id),
    ...(exercise.muscles_secondary ?? []).map((m) => m.id),
  ];
  const seen = new Set<string>();
  const groups: string[] = [];
  for (const id of ids) {
    const group = WGER_MUSCLE[id];
    if (!group || seen.has(group)) continue;
    seen.add(group);
    groups.push(group);
  }
  return groups;
}

export async function GET(request: Request) {
  const params = new URL(request.url).searchParams;
  const query = params.get("q")?.trim() ?? "";
  const language = params.get("language")?.trim() || "2";
  if (query.length < 2 || query.length > 80) {
    return Response.json({ error: "invalid_query" }, { status: 400 });
  }

  const url = new URL(WGER);
  url.searchParams.set("language", language);
  url.searchParams.set("name__icontains", query);
  url.searchParams.set("limit", "40");

  try {
    const response = await fetch(url, {
      headers: { Accept: "application/json", "User-Agent": "GymBro/1.0 (+https://web-one-opal-24.vercel.app)" },
      next: { revalidate: 3600 },
    });
    if (!response.ok) {
      return Response.json({ status: "unavailable", exercises: [] }, { status: 200 });
    }
    const payload = (await response.json()) as { results?: WgerExercise[] };
    const mapped = (payload.results ?? [])
      .map((item) => {
        const name = pickEnglishName(item.translations ?? []);
        if (!name) return null;
        return {
          id: item.id,
          uuid: item.uuid ?? null,
          name,
          category: item.category?.name ?? null,
          muscleGroups: muscleGroups(item),
        };
      })
      .filter((item): item is NonNullable<typeof item> => item != null);

    const exercises = rankExercises(query, dedupeExercises(mapped), 24);
    return Response.json(
      { status: "ok", exercises },
      { headers: { "Cache-Control": "public, s-maxage=600, stale-while-revalidate=86400" } },
    );
  } catch {
    return Response.json({ status: "unavailable", exercises: [] }, { status: 200 });
  }
}
