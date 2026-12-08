# Log Set Menu

**Choose from Menu** is a Shortcuts-only action — Apple does not expose it to third-party apps without installing a shortcut.

GymBro uses the **Log Set Menu** App Intent instead:

- Built into the app after install (Control Center, Siri, Shortcuts actions).
- When side is not preset, iOS shows a **system App Intents picker** (`requestDisambiguation`) with Bilateral / Left / Right.
- On iOS 26, `supportedModes: .foreground(.dynamic)` and `allowedExecutionTargets: .main` so Control Center can show that picker reliably.

Optional developer artifact: `LogMenuTest.source.shortcut` (manual Shortcuts flow, not required for users).
