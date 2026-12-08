import { copyFileSync, existsSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "../..");
const src = join(root, "packages/contracts/metadata.json");
const dest = join(dirname(fileURLToPath(import.meta.url)), "../src/contracts/metadata.json");

if (existsSync(src)) {
  mkdirSync(dirname(dest), { recursive: true });
  copyFileSync(src, dest);
  console.log("Synced metadata.json from packages/contracts");
}
