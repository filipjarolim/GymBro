#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
node packages/contracts/scripts/generate-manifests.mjs
node packages/contracts/scripts/generate-design-tokens.mjs
node web/scripts/sync-metadata.mjs
node scripts/verify-metadata.mjs
echo "Contracts synced to iOS, Android, and web (manifests + design tokens)."
