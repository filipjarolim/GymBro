# Architecture

## Today

- **iOS** (`apps/ios`): SwiftUI app (iOS 26+, iPhone), local workout state in App Group JSON, wger.de for exercises, Open Food Facts for packaged foods, USDA FoodData Central for generic foods (server key), Google sign-in (or continue on this device), trainer/athlete links, shared workout and food summaries, chats, optional Apple Health sync. GPS / MapKit route recording is **not** shipped yet (model field reserved).
- **Android** (`apps/android`): Jetpack Compose app mirroring iOS tabs/gates/offline JSON. Local storage is `filesDir/gymbro` (same filenames as App Group). Cloud stays auth/social/config/entitlements. Live Activity → ongoing notification; HealthKit → Health Connect; StoreKit → Play Billing later. Shared **design tokens** live in `packages/contracts/design-tokens.json` → generated `GymBroTokens` (Swift + Kotlin); UI chrome stays platform-native.
- **Web**: Next.js on Vercel — legal pages, public metadata API, health checks.
- **Contract**: `packages/contracts/metadata.json` generates Swift + Kotlin manifests and is copied into `web`. OpenAPI sketch: `packages/contracts/openapi.yaml`.

## Data flow (current)

```mermaid
flowchart LR
  Contracts[packages/contracts] --> iOSManifest[GymBroManifest.swift]
  Contracts --> AndroidManifest[GymBroManifest.kt]
  Contracts --> WebMeta[web metadata]
  wger[wger.de API] --> WgerAPI
  WgerAPI --> ExerciseViews
  WorkoutStore --> AppGroup[(App Group JSON)]
  AppGroup --> Widget[Widget / Live Activity]
  Vercel[web /api/v1] --> AppConfigurationService
  Vercel --> AndroidHome[Android HomeScreen]
  AppConfigurationService --> ProfileView
```

## Live Activity and rest notifications

Today updates are **local only** (`Activity.request` with `pushType: nil`): the app writes App Group state, refreshes the Live Activity, and schedules a time-sensitive local rest notification with Skip / Log set / Open actions. Island alerts fire only for rest complete. Finished sessions end with a Lock Screen summary (~20 minutes) and a Watch Smart Stack `.small` layout via `supplementalActivityFamilies`.

**Follow-up (needs Apple Push):** ActivityKit remote updates / push-to-start so the Island can alert after the process is suspended for a long time. That requires `aps-environment`, an APNs key in Vercel (`APNS_*`), token registration from `Activity.pushTokenUpdates` / `pushToStartTokenUpdates`, and a `liveactivity` APNs route that returns `not_configured` until secrets exist — same pattern as Google OAuth and IAP verify.

## Stack

| Layer | Choice | Notes |
|-------|--------|--------|
| Auth | Google OAuth (authorization code + PKCE) and an HMAC session | Client secret, `DATABASE_URL`, and `SESSION_SECRET` only in Vercel env. Until they are set, auth routes return `not_configured`. |
| Database | Postgres via `DATABASE_URL` | Profiles, trainer links, shared workout summaries, and chats. Schema is created on first use. Mobile clients talk only to the Vercel API. |
| Payments | StoreKit 2 + Play Billing (planned) + server validation | Entitlements foundation landed; enforcement off until launch |
| CDN / API | Vercel Functions | Same repo `web/` |
| Cross-platform | Native iOS + native Android | Shared brain = contracts + API; UI stays platform-native |

## Freemium / entitlements

Single catalog in `packages/contracts/metadata.json` (`monetization.plans` + product IDs).

```mermaid
flowchart LR
  Meta[metadata.json] --> Config[GET /api/v1/config]
  Meta --> Ents[GET /api/v1/entitlements]
  DB[(subscriptions)] --> Ents
  Ents --> EntStore[EntitlementStore]
  EntStore --> Gates[FeatureGate / Paywall]
```

- **`features.monetization.enforcement`**: when `false` (default), iOS unlocks everything; gates still exist for Bro chat, history window, and advanced stats.
- **`GET /api/v1/entitlements`**: anonymous free snapshot; signed-in users merge active `subscriptions` + `entitlement_overrides`.
- **`POST /api/v1/subscriptions/apple/verify`**: returns `not_configured` until `APPLE_IAP_*` env vars are set.
- To go live later: set `enforcement: true`, create App Store products matching catalog IDs, implement Apple verify, flip StoreKitService `isConfigured`.

## Compatibility API

Clients call `GET /api/v1/compatibility` on launch (low frequency, cached). Response includes `minIOS`, `minAndroid`, `minAPIVersion`, and `forceUpgrade` (future).

## Security

- TLS for all remote calls.
- No PII in widgets or logs.
- Report issues via `SECURITY.md`.
