# GymBro — agent map

Single entry point for AI and human contributors. **Do not duplicate** product IDs, API paths, or legal copy outside the sources below.

## Source of truth

| Concern | Path |
|--------|------|
| Product + API + legal metadata | `packages/contracts/metadata.json` |
| Design tokens (colors, spacing, radii) | `packages/contracts/design-tokens.json` |
| OpenAPI sketch | `packages/contracts/openapi.yaml` |
| Generated iOS constants | `apps/ios/Shared/GymBroManifest.swift`, `GymBroTokens.swift` |
| Generated Android constants | `apps/android/.../contracts/GymBroManifest.kt`, `GymBroTokens.kt` |
| Web reads metadata | `web/src/lib/metadata.ts` |
| Architecture & future backend/auth/DB | `docs/architecture.md` |
| Security reporting | `SECURITY.md` |
| App Store / production checklist | `docs/app-store-checklist.md` |
| License | `LICENSE` |

When changing bundle ID, application ID, min iOS/Android, API version, or legal effective date: update **metadata.json first**, then run:

```bash
./scripts/sync-contracts.sh
```

When changing shared colors / spacing / radii: edit **`design-tokens.json`** (iOS-canonical), then the same sync script. Do not hand-edit `GymBroTokens.swift` / `GymBroTokens.kt`. Platform chrome (liquid glass vs Material 3) stays native.
## Repository layout

```
GymBro-iOS/
├── apps/ios/            # SwiftUI app, widgets, Shared models
│   ├── GymBro/
│   ├── GymBroWidget/
│   ├── Shared/
│   └── project.yml      # xcodegen — run from apps/ios
├── apps/android/        # Jetpack Compose app (never linked into Xcode)
├── packages/contracts/  # Cross-platform JSON + OpenAPI + codegen
├── web/                 # Next.js — legal, marketing, public API on Vercel
└── docs/                # This file + architecture
```

iOS and Android are **separate binaries**. They share contracts, remote config, and the Vercel API — not UI source.

## iOS build

```bash
cd apps/ios && xcodegen generate && open GymBro.xcodeproj
```

After **iOS UI changes**, install on a physical device so Filip can verify:

```bash
./scripts/run-ios-device.sh
```

Override device: `GYM_BRO_DEVICE_ID=<udid> ./scripts/run-ios-device.sh`

Deployment target: **iOS 26** (see metadata). App Group: `group.com.filipjarolim.gymbro`.

## Android build

```bash
cd apps/android
# optional: echo "sdk.dir=$HOME/Library/Android/sdk" > local.properties
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
./gradlew :app:assembleDebug
```

Needs **JDK 17** (AGP does not run on JDK 25). Min SDK / application ID come from `metadata.json` via generated `GymBroManifest.kt`.

### Android stand-ins (not 1:1 with Apple APIs)

| iOS | Android |
|-----|---------|
| Live Activity / Dynamic Island | Foreground service + ongoing notification (`ActiveWorkoutService`) |
| HealthKit | Health Connect toggle in You (read/write wiring follows) |
| App Group JSON | `filesDir/gymbro/*.json` + SharedPreferences (same filenames as iOS) |
| StoreKit paywall | Soft-gated Pro sheet; Play Billing later |
| Widgets / App Intents | Streak `AppWidgetProvider`; App Actions later |

Parity target: same tabs, gates, copy, offline models — Material 3 forest chrome, not liquid glass pixels.

## Web / API

```bash
cd web && npm install && npm run build
```

Public routes: `/`, `/about`, `/privacy`, `/terms`, `/api/health`, `/api/v1/config`, `/api/v1/compatibility`.

Secrets: **never** in `EXPO_PUBLIC_*` or iOS plist. Use Vercel env (see `web/.env.example`) for future OAuth and database URLs.

Production web: https://web-one-opal-24.vercel.app (Vercel project `web`, root `web/`). After `metadata.json` changes, run `./scripts/sync-contracts.sh`.

## Conventions

- **Language**: UI strings live in `apps/ios/Shared/Localizable.xcstrings` (English source, Czech translation). Add a language with a case on `AppLanguage` plus that locale in the catalog. Web legal pages stay English.
- **No mock user data** in production paths; stubs return explicit `not_configured` states.
- **Battery**: prefer cached network (see `WgerAPI`, `AppConfigurationService`), coalesce App Group writes, avoid redundant `refreshFromSharedStorage`.
- **Components**: use `GymBro/Design/Components` and `GymBroMotion` instead of one-off padding/glass/animation.
- **Spacing**: use `GymBroSpacing` / `GymBroUX` (`Shared/GymBroSpacing.swift`) — screen inset 20, card pad 16, radii from `GymBroSpacing.Radius`.

## Integrations checklist (future)

- [ ] Google OAuth — app and API are implemented; set `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `DATABASE_URL`, and `SESSION_SECRET` in Vercel (`web/.env.example`) before sign-in can succeed
- [ ] Database — schema is applied on first request when `DATABASE_URL` is set; clients use the API only
- [x] Freemium foundation → entitlements catalog, `/api/v1/entitlements`, Paywall shell, soft enforcement (`enforcement: false`)
- [ ] Subscriptions → App Store / Play products + server verify
- [x] Remote config → `GET /api/v1/config` (includes monetization plan)
- [x] Android shell → Compose gate + 5 tabs (Home/Journal/Food/You/Bro), offline stores, workout/food/Bro parity path
