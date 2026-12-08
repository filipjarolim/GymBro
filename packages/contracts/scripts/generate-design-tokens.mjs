#!/usr/bin/env node
/**
 * Generate GymBroTokens.swift + GymBroTokens.kt from design-tokens.json.
 * Source of truth: packages/contracts/design-tokens.json (iOS-canonical values).
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "../../..");
const tokens = JSON.parse(
  readFileSync(join(root, "packages/contracts/design-tokens.json"), "utf8"),
);

const swiftPath = join(root, "apps/ios/Shared/GymBroTokens.swift");
const kotlinPath = join(
  root,
  "apps/android/app/src/main/java/com/filipjarolim/gymbro/contracts/GymBroTokens.kt",
);

function assertHex(name, value) {
  if (typeof value !== "string" || !/^#[0-9A-Fa-f]{6}$/.test(value)) {
    throw new Error(`Invalid color ${name}: ${value}`);
  }
}

function hexToSwiftRGB(hex) {
  const n = parseInt(hex.slice(1), 16);
  const r = ((n >> 16) & 255) / 255;
  const g = ((n >> 8) & 255) / 255;
  const b = (n & 255) / 255;
  return { r: r.toFixed(6), g: g.toFixed(6), b: b.toFixed(6) };
}

function hexToKotlinArgb(hex) {
  return `0xFF${hex.slice(1).toUpperCase()}`;
}

for (const [name, value] of Object.entries(tokens.colors)) {
  assertHex(name, value);
}

const swiftColors = Object.entries(tokens.colors)
  .map(([name, hex]) => {
    const { r, g, b } = hexToSwiftRGB(hex);
    return `        static let ${name} = Color(red: ${r}, green: ${g}, blue: ${b}) // ${hex.toUpperCase()}`;
  })
  .join("\n");

const swiftSpacing = Object.entries(tokens.spacing)
  .map(([name, value]) => `        static let ${name}: CGFloat = ${value}`)
  .join("\n");

const swiftRadius = Object.entries(tokens.radius)
  .map(([name, value]) => `        static let ${name}: CGFloat = ${value}`)
  .join("\n");

const swiftScreen = Object.entries(tokens.screen)
  .map(([name, value]) => `        static let ${name}: CGFloat = ${value}`)
  .join("\n");

const kotlinColors = Object.entries(tokens.colors)
  .map(([name, hex]) => `        val ${name} = Color(${hexToKotlinArgb(hex)})`)
  .join("\n");

const kotlinSpacing = Object.entries(tokens.spacing)
  .map(([name, value]) => `        const val ${name} = ${value}`)
  .join("\n");

const kotlinRadius = Object.entries(tokens.radius)
  .map(([name, value]) => `        const val ${name} = ${value}`)
  .join("\n");

const kotlinScreen = Object.entries(tokens.screen)
  .map(([name, value]) => `        const val ${name} = ${value}`)
  .join("\n");

const swift = `import SwiftUI

/// GENERATED from packages/contracts/design-tokens.json — run \`./scripts/sync-contracts.sh\`.
/// Do not hand-edit. Prefer these tokens over magic numbers; platform chrome stays native.
enum GymBroTokens {
    enum ColorToken {
${swiftColors}
    }

    enum Spacing {
${swiftSpacing}
    }

    enum Radius {
${swiftRadius}
    }

    enum Screen {
${swiftScreen}
    }
}
`;

const kotlin = `package com.filipjarolim.gymbro.contracts

import androidx.compose.ui.graphics.Color

/**
 * GENERATED from packages/contracts/design-tokens.json — run \`./scripts/sync-contracts.sh\`.
 * Do not hand-edit. iOS-canonical values; Compose interprets them via Material 3.
 */
object GymBroTokens {
    object ColorToken {
${kotlinColors}
    }

    object Spacing {
${kotlinSpacing}
    }

    object Radius {
${kotlinRadius}
    }

    object Screen {
${kotlinScreen}
    }
}
`;

mkdirSync(dirname(swiftPath), { recursive: true });
mkdirSync(dirname(kotlinPath), { recursive: true });
writeFileSync(swiftPath, swift);
writeFileSync(kotlinPath, kotlin);
console.log(`Wrote ${swiftPath.replace(root + "/", "")}`);
console.log(`Wrote ${kotlinPath.replace(root + "/", "")}`);
