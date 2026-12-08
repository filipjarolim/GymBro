const DESCRIPTION_LIMIT = 320;

export function normalizedNameKey(name: string): string {
  return name
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

export function pickEnglishName(translations: Array<{ language?: number; name?: string }>): string {
  const preferred = translations.find((t) => t.language === 2 && t.name?.trim());
  if (preferred?.name) return preferred.name.trim();
  const latin = translations.find((t) => t.name?.trim() && isLikelyLatinName(t.name));
  return latin?.name?.trim() ?? "";
}

export function trimmedDescription(html: string | undefined | null): string {
  if (!html?.trim()) return "";
  const plain = html
    .replace(/<[^>]+>/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  if (plain.length <= DESCRIPTION_LIMIT) return plain;
  return `${plain.slice(0, DESCRIPTION_LIMIT).trim()}…`;
}

export function dedupeExercises<T extends { id: number; name: string }>(items: T[]): T[] {
  const best = new Map<string, T>();
  for (const item of items) {
    const key = normalizedNameKey(item.name);
    if (!key) continue;
    if (!best.has(key)) best.set(key, item);
  }
  return [...best.values()].sort((a, b) => a.name.localeCompare(b.name, "en"));
}

export function rankExercises<T extends { id: number; name: string }>(
  query: string,
  items: T[],
  limit = 24,
): T[] {
  const needle = query.trim().toLowerCase();
  if (needle.length < 2) return [];
  const scored: Array<{ score: number; item: T }> = [];
  for (const item of items) {
    const name = item.name.toLowerCase();
    let score = 10;
    if (name === needle) score = 0;
    else if (name.startsWith(needle)) score = 1;
    else if (name.includes(needle)) score = 2;
    else continue;
    scored.push({ score, item });
  }
  return dedupeExercises(
    scored
      .sort((a, b) => (a.score !== b.score ? a.score - b.score : a.item.name.localeCompare(b.item.name, "en")))
      .map((row) => row.item),
  ).slice(0, limit);
}

function isLikelyLatinName(value: string): boolean {
  const latin = [...value].filter((ch) => /[\p{L}\p{N}\s\-()']/u.test(ch)).length;
  return latin / value.length > 0.85;
}
