# Security policy

## Supported versions

| Component | Version |
|-----------|---------|
| GymBro iOS | Latest App Store / TestFlight build |
| gymbro-web (Vercel) | Production deployment from `main` |

## Reporting a vulnerability

Do **not** open public issues for security problems.

Contact the publisher using the method listed on the App Store product page for GymBro, or the
repository owner if you have private access. Include steps to reproduce and impact.

We aim to acknowledge reports within 7 days.

## Scope

- iOS app, widget extension, and App Intents
- `web/` API routes and legal pages on Vercel

Out of scope: wger.de infrastructure (report to wger directly).

## Secrets

- Production secrets live only in Vercel project settings and Apple Developer / App Store Connect.
- Never commit `.env`, keys, or provisioning profiles.
