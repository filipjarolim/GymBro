import { readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const contract = JSON.parse(
  readFileSync(join(root, "packages/contracts/metadata.json"), "utf8"),
);
const webCopy = JSON.parse(
  readFileSync(join(root, "web/src/contracts/metadata.json"), "utf8"),
);
const tokens = JSON.parse(
  readFileSync(join(root, "packages/contracts/design-tokens.json"), "utf8"),
);
const swift = readFileSync(join(root, "apps/ios/Shared/GymBroManifest.swift"), "utf8");
const kotlin = readFileSync(
  join(root, "apps/android/app/src/main/java/com/filipjarolim/gymbro/contracts/GymBroManifest.kt"),
  "utf8",
);
const swiftTokens = readFileSync(join(root, "apps/ios/Shared/GymBroTokens.swift"), "utf8");
const kotlinTokens = readFileSync(
  join(root, "apps/android/app/src/main/java/com/filipjarolim/gymbro/contracts/GymBroTokens.kt"),
  "utf8",
);

const checks = [
  ["bundleIdentifier", contract.product.bundleIdentifier, swift.includes(`bundleIdentifier = "${contract.product.bundleIdentifier}"`)],
  ["applicationId", contract.product.applicationId, kotlin.includes(`applicationId = "${contract.product.applicationId}"`)],
  ["appGroup", contract.product.appGroupIdentifier, swift.includes(`appGroupIdentifier = "${contract.product.appGroupIdentifier}"`)],
  ["minIOS", contract.compatibility.minIOS, swift.includes(`minIOS = "${contract.compatibility.minIOS}"`)],
  ["minAndroid", contract.compatibility.minAndroid, kotlin.includes(`minAndroid = "${contract.compatibility.minAndroid}"`)],
  ["defaultAPIBaseURL", contract.product.defaultAPIBaseURL, kotlin.includes(`defaultAPIBaseURL = "${contract.product.defaultAPIBaseURL}"`)],
  ["web copy", "schemaVersion", contract.schemaVersion === webCopy.schemaVersion],
  ["token forest", tokens.colors.forest, swiftTokens.includes(tokens.colors.forest.toUpperCase()) && kotlinTokens.includes(tokens.colors.forest.slice(1).toUpperCase())],
  ["token spacing xl", tokens.spacing.xl, swiftTokens.includes(`xl: CGFloat = ${tokens.spacing.xl}`) && kotlinTokens.includes(`xl = ${tokens.spacing.xl}`)],
];

const failed = checks.filter(([, , ok]) => !ok);
if (failed.length) {
  console.error("Metadata verification failed:");
  for (const [label] of failed) console.error(` - ${label}`);
  process.exit(1);
}
console.log("Metadata OK (contract, web copy, Swift + Kotlin manifests + design tokens).");
