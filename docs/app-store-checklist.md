# App Store / production checklist

Source of truth for shipping GymBro to App Store Connect. Update this when review requirements change.

## Compatibility (product decision)

| Item | Current |
|------|---------|
| Min iOS | **26.0** (`packages/contracts/metadata.json`, `project.yml`) |
| Devices | **iPhone only** (`TARGETED_DEVICE_FAMILY: 1`) |
| Orientations | Portrait |

iOS 26 is intentional (Liquid Glass / Control Center controls). Older OS versions are **out of scope** until the deployment target is lowered and `#available` audits are done. Within iOS 26, the UI must work on compact and large iPhones (Dynamic Island / home indicator / SE-class if Apple ships iOS 26 there).

## Required before submit (in repo)

- [x] `ITSAppUsesNonExemptEncryption` = false (HTTPS-only)
- [x] Privacy usage strings for Camera, Health (read/write), Notifications
- [x] **No** unused Location usage string (removed until GPS tracking ships)
- [x] `PrivacyInfo.xcprivacy` on app + widget (UserDefaults CA92.1 + 1C8F.1, FileTimestamp C617.1)
- [x] Privacy Policy + Terms linked in Profile (`/privacy`, `/terms` on production host)
- [x] Account deletion when signed in with Google
- [x] Auth/session tokens in Keychain (`AfterFirstUnlockThisDeviceOnly`)
- [x] `not_configured` responses never leak env var names
- [x] Paywall / Bro copy honest while StoreKit + real AI are not live
- [x] API base URL override gated to **DEBUG** only

## App Store Connect (manual)

- [ ] Privacy Nutrition Label (Health, workout data on device, email/name if Google sign-in, etc.)
- [ ] Age rating questionnaire
- [ ] Accessibility Nutrition Label (optional but recommended)
- [ ] Screenshots for required device sizes
- [ ] Support URL + marketing URL (legal site)
- [ ] App Review notes: demo account **or** “Continue on this device”; list external services (wger, Open Food Facts, Google OAuth when enabled, Vercel API)
- [ ] Export compliance (matches `ITSAppUsesNonExemptEncryption`)
- [ ] Create IAP products only when `StoreKitService.isConfigured` flips and `APPLE_IAP_*` is set

## Still planned (do not sell as live)

| Feature | Status |
|---------|--------|
| StoreKit Pro purchase | `isConfigured == false` |
| Real Bro AI | Local tip coach only |
| GPS / MapKit routes | Model field exists; no CoreLocation yet |
| Universal Links for OAuth | Custom scheme `gymbro://` today — prefer Associated Domains before wide release |
| Cloud sync / data export | Catalog placeholders; not sold in paywall until implemented |

## Review risk reminders

1. **Guideline 2.1** — unfinished / broken purchases → keep Notify-me CTA while enforcement is off.
2. **Guideline 5.1.1** — purpose strings must match real APIs (no Location without GPS).
3. **Privacy manifests** — ITMS-91053 if Required Reason APIs are undeclared.
4. **Account deletion** — required when account creation is offered (already wired).
