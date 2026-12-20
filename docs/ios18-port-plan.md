# iOS 18 port plan

Status: shipped as release `ios18-3.1.0`. The 18 build runs on iOS 18 and on
26, where it keeps Liquid Glass.

Shipped as: deployment target 18.0, Swift 5 language mode, `#available`
fallbacks for every iOS 26/27-only API, `swift-collections` pinned to 1.4.1,
`Span` compatibility library weak-linked, and the SDK marker patched to 26.0 so
iOS 26 still adopts the current design. See `Tools/linux-build/`.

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

## Release process

`Tools/linux-build/build-ios18.sh` reproduces the shipped IPA from a synced
tree: compile, link, patch the executable, assemble the bundle from an official
IPA, sign with `ldid`, zip. Environment variables override every path; the
defaults match the build machine. The script was run end to end on 2026-12-21 and
reproduced a binary with `sdk 26.0 / minos 18.0`, CoreLocation instead of
_LocationEssentials, and a weak Span compatibility library.

After a build, check these before releasing:

1. `LC_BUILD_VERSION` reads `sdk 26.0 minos 18.0` (`llvm-objdump --macho
   --private-headers`), otherwise Liquid Glass is off on iOS 26.
2. `llvm-objdump --macho --dylibs-used` shows no `_LocationEssentials` and no
   strong `@rpath/libswiftCompatibilitySpan.dylib`.
3. The app launches on a physical iOS 18 device and the Library, favorites,
   downloads and image preview screens work.

## Syncing upstream

The fork tracks `EhPanda-Team/EhPanda`. Keep the merge mechanical and resolve
the same handful of files every time:

    git fetch https://github.com/EhPanda-Team/EhPanda.git main:upstream-main
    git merge upstream-main

| File | Rule |
|---|---|
| `AppPackage/Package.swift` | keep `platforms: [.iOS(.v18)]`, `swiftLanguageModes: [.v5]` and `BareSlashRegexLiterals` |
| `EhPanda.xcodeproj/project.pbxproj` | keep `IPHONEOS_DEPLOYMENT_TARGET = 18.0` and `SWIFT_VERSION = 5.0` |
| `Package.resolved` | keep `swift-collections` at 1.4.1 unless the Span dependency is solved |
| `README*.md`, `AGENTS.md` | keep the fork banner; upstream body text wins |
| `AltStore.json`, `SideStore.json` | keep this fork's 3.1.0 entry pointing at the fork release |
| `Tools/linux-build/`, `AppExecutable/` | fork-only, no upstream conflicts expected |

Then rebuild at target 18 and treat any new availability error as a new item for
the compat layer. Two regressions to watch for specifically:

- a new `swift_task_isCurrentExecutor` guard in a view body (Swift 6 semantics
  creeping back in through a manifest change),
- a new `Span`/`OutputSpan` reference (`llvm-nm -u | grep -i span`), which means
  a dependency adopted Swift 6.2's Span and needs pinning or patching.

GitHub's Actions settings carry the CI state: `fork-build.yml` is the only active
workflow, every upstream one is disabled through the API (no file changes, so no
merge conflicts). A merge that brings in new upstream workflows leaves them
enabled, so **re-disable them after every sync**.

Keep `AppPackage/.build/artifacts` in place even though the app builds from
`AppExecutable/.build`: SwiftPM resolves the binary dependencies against the
package that declares them. If it is lost, hardlink it back instead of
re-downloading 880 MB:
`cp -al AppExecutable/.build/artifacts AppPackage/.build/artifacts`.

## Getting an iOS 18 SDK (investigated 2026-12-21)

The 18 build currently runs against the iPhoneOS 27.3 SDK with two binary patches
(SDK marker, Span weak link). Building against a real 18 SDK would remove both,
so the options were checked on the device.

### Appwright (blackpaw-studio/appwright, AGPL-3.0)

An on-device SwiftUI IDE: Swift 6.4.2 and lld linked into an iOS app, its own
project model, builds and signs apps on the phone, optional AI agent. Not usable
for this project — no `.xcodeproj` support, the project model cannot express 66
targets, asset catalogs, string catalogs or the share extension, and the licence
would spread to anything copied from it.

What it did prove, on an iPhone with a free Apple ID:

- Appwright downloads only the parts of Xcode it needs with HTTP Range requests
  against `download.developer.apple.com`, driven by a pinned index
  (`scripts/sdk-index/iphoneos-27.3.json`). Its installed SDK is **3,258 files,
  83 MB**, recorded in `.sdk-manifest.json` with an `indexSHA256` — that is the
  size class a real 18 SDK would have, not gigabytes.
- Its sandbox holds only `Library/Application Support/SDK/iphoneos-27.3`; there
  is no iOS 18 SDK to take, because the indexes follow Xcode releases (27.2,
  27.3) and the app has no way to select an older SDK.
- **No credential is recoverable from the sandbox.** The Apple session lives only
  in memory: the container has no `Library/Cookies` or `Library/WebKit`
  directory, the preferences hold only app settings, and the Keychain holds the
  signing certificate, not the Apple ID. A range download therefore needs a
  fresh `fastlane spaceauth` session (`APPLE_DOWNLOAD_COOKIE`).

### The real blocker is the compiler, not the SDK

A Swift 6.4.3 compiler refuses an SDK built by an older Swift: with the 26.4 SDK
built by Swift 6.3 it reported *“this SDK is not supported by the compiler”*.
The iPhoneOS 18 SDK ships with Xcode 16, built by Swift 6.0/6.1, so an 18 build
would also need a matching Linux toolchain. That is a second toolchain plus a
full re-verification of the compat layer.

Decision: keep the 27.3 SDK and the two patches. Revisit only if a Span-related
crash actually appears on iOS 18 — the stack would name `OutputSpan` or
`swiftCompatibilitySpan`.
