<p align="center">
  <img src="apps/ios/GymBro/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="96" alt="GymBro">
</p>

<h1 align="center">GymBro</h1>

<p align="center">
  Native workout tracker for iPhone and Android.<br>
  Log sessions, browse exercises, keep a food diary, and train with Bro.
</p>

<p align="center">
  <a href="https://web-one-opal-24.vercel.app">Website</a>
  ·
  <a href="https://web-one-opal-24.vercel.app/privacy">Privacy</a>
  ·
  <a href="https://web-one-opal-24.vercel.app/terms">Terms</a>
  ·
  <a href="./LICENSE">MIT</a>
</p>

iOS 26 (SwiftUI) and Android (Jetpack Compose) are separate apps. They share one contract file and one public API, not one UI codebase.

## What you can do

- **Train** — start a workout, pick exercises from the [wger](https://wger.de) catalog, and review the session afterwards.
- **Eat** — food diary, barcode lookup, recipes, and supplements. Packaged foods come from Open Food Facts; generic foods from USDA FoodData Central.
- **Journal** — a written log next to the training history.
- **Bro** — an on-device companion on the Bro tab. Pro adds the longer AI chat.
- **People** — Google sign-in, trainer and athlete links, shared workouts, and chat.
- **On the lock screen** — iOS Live Activity and widgets. Android uses an ongoing workout notification and a streak widget.
- **Health** — optional HealthKit on iOS. Android has a Health Connect toggle.

The interface is English and Czech. Free includes tracking, the food diary, supplements, the journal, and Bro presence. Cloud sync and store billing are in the catalog and not enforced yet.

## How the repo is split

```mermaid
flowchart LR
  contracts["packages/contracts"]
  ios["apps/ios"]
  android["apps/android"]
  web["web on Vercel"]
  contracts --> ios
  contracts --> android
  contracts --> web
  ios --> web
  android --> web
```

| Path | What lives there |
|------|------------------|
| `apps/ios/` | SwiftUI app, widget, Live Activity, App Intents, Shortcuts |
| `apps/android/` | Jetpack Compose app |
| `packages/contracts/` | Product metadata, design tokens, OpenAPI, codegen |
| `web/` | Marketing, Terms, Privacy, and `/api/v1/*` |
| `docs/AGENTS.md` | Map for people and agents changing the product |

Bundle ID `com.filipjarolim.GymBro`. App Group `group.com.filipjarolim.gymbro`. Minimum iOS 26 and Android API 26.

After editing `packages/contracts/metadata.json` or `design-tokens.json`:

```bash
./scripts/sync-contracts.sh
```

That regenerates the Swift and Kotlin manifests. Do not hand-edit those files.

## Run it

**iPhone** — from the repo root, on a paired device:

```bash
./scripts/run-ios-device.sh
```

Or open the project yourself:

```bash
cd apps/ios && xcodegen generate && open GymBro.xcodeproj
```

**Android** — JDK 17:

```bash
cd apps/android
./gradlew :app:assembleDebug
```

**Site and API:**

```bash
cd web && npm install && npm run build
```

Production: [web-one-opal-24.vercel.app](https://web-one-opal-24.vercel.app). Public reads are `GET /api/v1/config` and `GET /api/v1/compatibility`.

## License

Code is [MIT](./LICENSE), copyright Filip Jarolim. Exercise text and images stay under the licenses their wger contributors chose. Report vulnerabilities the way [SECURITY.md](./SECURITY.md) describes — not in a public issue.
