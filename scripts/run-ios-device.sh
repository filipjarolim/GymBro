#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IOS="$ROOT/apps/ios"
cd "$IOS"

DEVICE_ID="${GYM_BRO_DEVICE_ID:-00008150-00011DAC2146401C}"
BUNDLE_ID="com.filipjarolim.GymBro"

xcodegen generate
xcodebuild \
  -scheme GymBro \
  -configuration Debug \
  -destination "platform=iOS,id=${DEVICE_ID}" \
  -derivedDataPath "$ROOT/.derivedData" \
  -allowProvisioningUpdates \
  -skipMacroValidation \
  build

APP="${ROOT}/.derivedData/Build/Products/Debug-iphoneos/GymBro.app"
xcrun devicectl device install app --device "${DEVICE_ID}" "${APP}"
xcrun devicectl device process launch --device "${DEVICE_ID}" "${BUNDLE_ID}"

echo "Installed and launched ${BUNDLE_ID} on ${DEVICE_ID}"
