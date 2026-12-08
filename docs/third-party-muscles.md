# Muscle body rendering

GymBro uses **[MuscleMap](https://github.com/melihcolpan/MuscleMap)** (MIT) for:

1. The interactive body heat map (`MuscleBodyMapView`)
2. Per-muscle list/chip thumbnails (`MuscleGlyph`) — the same SVG paths, cropped

Path data comes from the fitness-standard [body-highlighter](https://www.npmjs.com/package/react-body-highlighter) / MuscleMap model (MIT). We do **not** embed [wger](https://wger.de) muscle SVGs (AGPL).

Integration: SPM `MuscleMap` 1.6.4+, bridge in `GymBro/Services/MuscleMapBridge.swift`.
