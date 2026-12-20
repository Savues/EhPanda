# iOS 18 port plan

Status: first pass landed on `port/ios18-minimum`. The 26 floor remains the
shipped baseline; 18 is being brought up in parallel.

## Scope

Bring the 3.1.0 code base down to iOS / iPadOS 18.0 by using each system's own
look: Liquid Glass on 26+, ordinary materials and controls on 18–25. No visual
emulation of Liquid Glass on older systems.

Background downloads are **not** in scope for this pass. On 18 the continued
processing task is unavailable, so downloads pause when the app leaves the
foreground and resume on return.

## Work items

1. **Compat layer** — `AppTools/LegacyUICompat.swift`: `scrollEdgeEffectStyle`,
   `scrollEdgeEffectHidden`, `safeAreaBar`, `glassEffect`, glass button styles,
   `ToolbarSpacer`, `navigationSubtitle`. Done; call sites routed through it.
2. **Remaining API waves** — every build at target 18 surfaces the next module's
   iOS 26-only APIs (button roles, layout attributes, web view edge effects, …).
   Iterate until the graph compiles.
3. **`_LocationEssentials`** — a binary built against the iOS 27 SDK carries
   `LC_LOAD_DYLIB /System/Library/Frameworks/_LocationEssentials.framework/…`,
   which does not exist on 18 and aborts launch in dyld. Two options:
   link `CoreLocation` explicitly and drop the load command post-link, or build
   the 18 variant against an iPhoneOS 18 SDK.

## Future work (explicitly deferred)

Long-running background work would need the keep-alive pattern proven in
WQFiles — silent audio, a background location session and a re-armed
`beginBackgroundTask` — plus `UIBackgroundModes = audio, location`. That trades
battery and an always-on location indicator for continued downloads, so it is
deliberately out of this pass and recorded here as a later option.
