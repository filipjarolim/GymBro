import assert from "node:assert/strict";
import test from "node:test";
import {
  dedupeExercises,
  normalizedNameKey,
  pickEnglishName,
  rankExercises,
  trimmedDescription,
} from "./exerciseCatalog.ts";

test("normalizedNameKey folds case and punctuation", () => {
  assert.equal(normalizedNameKey("Bench   Press!"), normalizedNameKey("bench press"));
});

test("pickEnglishName prefers language 2", () => {
  const name = pickEnglishName([
    { language: 9, name: "Tlaky na lavici" },
    { language: 2, name: "Bench press" },
  ]);
  assert.equal(name, "Bench press");
});

test("dedupeExercises keeps one entry per normalized name", () => {
  const out = dedupeExercises([
    { id: 1, name: "Bench Press" },
    { id: 2, name: "bench press" },
  ]);
  assert.equal(out.length, 1);
});

test("rankExercises prefers prefix matches", () => {
  const ranked = rankExercises("bench", [
    { id: 2, name: "Incline Bench Press" },
    { id: 1, name: "Bench Press" },
  ]);
  assert.equal(ranked[0]?.id, 1);
});

test("trimmedDescription strips html and caps length", () => {
  const long = "a".repeat(400);
  const out = trimmedDescription(`<p>${long}</p>`);
  assert.ok(out.length <= 321);
  assert.ok(out.endsWith("…"));
});
