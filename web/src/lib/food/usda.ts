export type USDAFood = {
  id: string;
  name: string;
  dataType: string | null;
  servingGrams: number | null;
  servingLabel: string | null;
  calories: number | null;
  protein: number | null;
  carbs: number | null;
  fat: number | null;
  saturatedFat: number | null;
  sugars: number | null;
  fiber: number | null;
  salt: number | null;
};

type USDANutrient = {
  nutrientNumber?: string;
  nutrientName?: string;
  unitName?: string;
  value?: number;
};

type USDAHit = {
  fdcId?: number;
  description?: string;
  dataType?: string;
  servingSize?: number;
  servingSizeUnit?: string;
  householdServingFullText?: string;
  foodNutrients?: USDANutrient[];
};

const PER_100G: Record<string, keyof Pick<USDAFood, "calories" | "protein" | "carbs" | "fat" | "saturatedFat" | "sugars" | "fiber">> = {
  "208": "calories",
  "203": "protein",
  "205": "carbs",
  "204": "fat",
  "606": "saturatedFat",
  "269": "sugars",
  "291": "fiber",
};

export function normalizeFoodName(name: string): string {
  return name
    .toLowerCase()
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .replace(/\d+(?:[.,]\d+)?\s*(?:kg|mg|ml|cl|oz|lbs|lb|g|l)\b/gi, " ")
    .replace(/[^a-z0-9]+/g, " ")
    .trim()
    .replace(/\s+/g, " ");
}

function nutrientScore(food: USDAFood): number {
  const filled = [
    food.calories,
    food.protein,
    food.carbs,
    food.fat,
    food.saturatedFat,
    food.sugars,
    food.fiber,
    food.salt,
  ].filter((value) => value != null).length;
  return filled + (food.dataType === "Foundation" ? 2 : 0);
}

function hasAnyNutrient(food: USDAFood): boolean {
  return nutrientScore(food) > (food.dataType === "Foundation" ? 2 : 0);
}

export function dedupeUSDAFoods(foods: USDAFood[]): USDAFood[] {
  const index = new Map<string, number>();
  const output: USDAFood[] = [];
  for (const food of foods) {
    const key = normalizeFoodName(food.name);
    if (!key) continue;
    const existing = index.get(key);
    if (existing == null) {
      index.set(key, output.length);
      output.push(food);
      continue;
    }
    if (nutrientScore(food) > nutrientScore(output[existing])) {
      output[existing] = food;
    }
  }
  return output;
}

function servingGrams(size: number | undefined, unit: string | undefined): number | null {
  if (typeof size !== "number" || !Number.isFinite(size) || size <= 0 || size > 1500) return null;
  switch ((unit ?? "G").toUpperCase()) {
    case "G":
    case "GRM":
    case "GM":
    case "ML":
    case "MLT":
      return size;
    case "MG":
      return size / 1000;
    case "KG":
      return size * 1000;
    default:
      return null;
  }
}

export function mapUSDAFoods(payload: unknown): USDAFood[] {
  if (!payload || typeof payload !== "object") return [];
  const foods = (payload as { foods?: unknown }).foods;
  if (!Array.isArray(foods)) return [];
  const mapped = foods.flatMap((item) => {
    const food = item as USDAHit;
    if (typeof food.fdcId !== "number" || typeof food.description !== "string") return [];
    const name = food.description.trim();
    if (!name) return [];
    const record: USDAFood = {
      id: String(food.fdcId),
      name,
      dataType: food.dataType?.trim() || null,
      servingGrams: servingGrams(food.servingSize, food.servingSizeUnit),
      servingLabel: food.householdServingFullText?.trim() || null,
      calories: null,
      protein: null,
      carbs: null,
      fat: null,
      saturatedFat: null,
      sugars: null,
      fiber: null,
      salt: null,
    };
    let sodiumMg: number | null = null;
    for (const nutrient of food.foodNutrients ?? []) {
      const number = nutrient.nutrientNumber;
      const value = nutrient.value;
      if (!number || typeof value !== "number" || !Number.isFinite(value)) continue;
      const field = PER_100G[number];
      if (field) {
        record[field] = value;
      } else if (number === "307") {
        const unit = (nutrient.unitName ?? "MG").toUpperCase();
        sodiumMg = unit === "G" ? value * 1000 : value;
      }
    }
    if (sodiumMg != null) record.salt = (sodiumMg * 2.5) / 1000;
    return hasAnyNutrient(record) ? [record] : [];
  });
  return dedupeUSDAFoods(mapped);
}

export async function searchUSDA(query: string, apiKey: string): Promise<USDAFood[]> {
  const url = new URL("https://api.nal.usda.gov/fdc/v1/foods/search");
  url.searchParams.set("query", query);
  url.searchParams.set("pageSize", "25");
  url.searchParams.set("dataType", "Foundation,SR Legacy");
  url.searchParams.set("api_key", apiKey);

  const response = await fetch(url, {
    headers: { Accept: "application/json" },
    signal: AbortSignal.timeout(12_000),
    next: { revalidate: 300 },
  });
  if (!response.ok) throw new Error("usda_unavailable");
  return mapUSDAFoods(await response.json());
}
