#!/usr/bin/env node
/**
 * Generate platform manifests from packages/contracts/metadata.json.
 * Source of truth: metadata.json — do not hand-edit generated files.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "../../..");
const meta = JSON.parse(
  readFileSync(join(root, "packages/contracts/metadata.json"), "utf8"),
);

const swiftPath = join(root, "apps/ios/Shared/GymBroManifest.swift");
const kotlinPath = join(
  root,
  "apps/android/app/src/main/java/com/filipjarolim/gymbro/contracts/GymBroManifest.kt",
);

function swiftStringArray(values) {
  return `[${values.map((v) => `"${v}"`).join(", ")}]`;
}

function routeSwiftConsts(routes) {
  const lines = [];
  for (const [key, path] of Object.entries(routes)) {
    if (path.includes(":id")) continue;
    lines.push(`        static let ${key} = "${path}"`);
  }
  return lines.join("\n");
}

function routeKotlinConsts(routes) {
  const lines = [];
  for (const [key, path] of Object.entries(routes)) {
    if (path.includes(":id")) continue;
    lines.push(`        const val ${key} = "${path}"`);
  }
  return lines.join("\n");
}

const swift = `import Foundation

/// GENERATED from packages/contracts/metadata.json — run \`node packages/contracts/scripts/generate-manifests.mjs\`.
enum GymBroManifest {
    static let schemaVersion = ${meta.schemaVersion}
    static let productName = "${meta.product.name}"
    static let bundleIdentifier = "${meta.product.bundleIdentifier}"
    static let applicationId = "${meta.product.applicationId}"
    static let appGroupIdentifier = "${meta.product.appGroupIdentifier}"

    static let minIOS = "${meta.compatibility.minIOS}"
    static let minAndroid = "${meta.compatibility.minAndroid}"
    static let minAPIVersion = "${meta.compatibility.minAPIVersion}"
    static let supportedAPIVersions = ${swiftStringArray(meta.compatibility.supportedAPIVersions)}

    /// Production web/API host (Vercel). DEBUG-only override: UserDefaults \`gymbro.apiBaseURL\`.
    static let defaultAPIBaseURL = URL(string: "${meta.product.defaultAPIBaseURL}")!

    enum APIRoute {
${routeSwiftConsts(meta.api.routes)}

        static func socialLink(_ id: UUID) -> String {
            "/api/v1/social/links/\\(id.uuidString.lowercased())"
        }

        static func socialMessages(_ id: UUID) -> String {
            "/api/v1/social/conversations/\\(id.uuidString.lowercased())/messages"
        }
    }

    /// Placeholder StoreKit product IDs — not sold until monetization launches.
    enum Product {
        static let proMonthly = "${meta.monetization.products.proMonthly}"
        static let proYearly = "${meta.monetization.products.proYearly}"
        static let all: [String] = [proMonthly, proYearly]
    }
}
`;

const kotlin = `package com.filipjarolim.gymbro.contracts

/**
 * GENERATED from packages/contracts/metadata.json — run \`node packages/contracts/scripts/generate-manifests.mjs\`.
 */
object GymBroManifest {
    const val schemaVersion = ${meta.schemaVersion}
    const val productName = "${meta.product.name}"
    const val bundleIdentifier = "${meta.product.bundleIdentifier}"
    const val applicationId = "${meta.product.applicationId}"
    const val appGroupIdentifier = "${meta.product.appGroupIdentifier}"

    const val minIOS = "${meta.compatibility.minIOS}"
    const val minAndroid = "${meta.compatibility.minAndroid}"
    const val minAPIVersion = "${meta.compatibility.minAPIVersion}"
    val supportedAPIVersions: List<String> = listOf(${meta.compatibility.supportedAPIVersions.map((v) => `"${v}"`).join(", ")})

    const val defaultAPIBaseURL = "${meta.product.defaultAPIBaseURL}"

    object APIRoute {
${routeKotlinConsts(meta.api.routes)}

        fun socialLink(id: String): String =
            "/api/v1/social/links/\${id.lowercase()}"

        fun socialMessages(id: String): String =
            "/api/v1/social/conversations/\${id.lowercase()}/messages"
    }

    object Product {
        const val proMonthly = "${meta.monetization.products.proMonthly}"
        const val proYearly = "${meta.monetization.products.proYearly}"
        val all: List<String> = listOf(proMonthly, proYearly)
    }
}
`;

mkdirSync(dirname(swiftPath), { recursive: true });
mkdirSync(dirname(kotlinPath), { recursive: true });
writeFileSync(swiftPath, swift);
writeFileSync(kotlinPath, kotlin);
console.log(`Wrote ${swiftPath.replace(root + "/", "")}`);
console.log(`Wrote ${kotlinPath.replace(root + "/", "")}`);
