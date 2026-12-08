import assert from "node:assert/strict";
import test from "node:test";
import { dedupeUSDAFoods, mapUSDAFoods, normalizeFoodName } from "./usda.ts";

test("normalizeFoodName drops pack size and accents", () => {
  assert.equal(normalizeFoodName("Crème 500 g"), normalizeFoodName("creme"));
});

test("mapUSDAFoods keeps Foundation when the name matches and reads a serving", () => {
  const foods = mapUSDAFoods({
    foods: [
      {
        fdcId: 1,
        description: "Oats, 100 g",
        dataType: "SR Legacy",
        foodNutrients: [{ nutrientNumber: "208", value: 379 }],
      },
      {
        fdcId: 2,
        description: "Oats",
        dataType: "Foundation",
        servingSize: 40,
        servingSizeUnit: "g",
        householdServingFullText: "1/2 cup",
        foodNutrients: [
          { nutrientNumber: "208", value: 389 },
          { nutrientNumber: "203", value: 16.9 },
        ],
      },
      {
        fdcId: 3,
        description: "Mystery powder",
        dataType: "Foundation",
        foodNutrients: [],
      },
    ],
  });

  assert.equal(foods.length, 1);
  assert.equal(foods[0]?.id, "2");
  assert.equal(foods[0]?.calories, 389);
  assert.equal(foods[0]?.servingGrams, 40);
  assert.equal(foods[0]?.servingLabel, "1/2 cup");
});

test("dedupeUSDAFoods keeps the first slot when replacing a weaker row", () => {
  const foods = dedupeUSDAFoods([
    {
      id: "1",
      name: "Rice",
      dataType: "SR Legacy",
      servingGrams: null,
      servingLabel: null,
      calories: 100,
      protein: null,
      carbs: null,
      fat: null,
      saturatedFat: null,
      sugars: null,
      fiber: null,
      salt: null,
    },
    {
      id: "2",
      name: "Rice 1 kg",
      dataType: "Foundation",
      servingGrams: null,
      servingLabel: null,
      calories: 130,
      protein: 2.7,
      carbs: 28,
      fat: 0.3,
      saturatedFat: null,
      sugars: null,
      fiber: null,
      salt: null,
    },
  ]);
  assert.equal(foods.length, 1);
  assert.equal(foods[0]?.id, "2");
});
