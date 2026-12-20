# Building EhPanda without macOS

These scripts reproduce a signed, sideloadable IPA of this branch on Linux
(Ubuntu 24.04 + Swift 6.4.3 + an iPhoneOS 27.x SDK extracted from Xcode).

They exist because two Xcode-only build steps have no Linux equivalent:

- `STRING_CATALOG_GENERATE_SYMBOLS` — `gen_string_symbols.py` writes the
  `LocalizedStringResource` members Xcode would generate for the 25
  `.xcstrings` catalogs, using the catalog key and the module's own bundle.
  The generated files must not be committed: Xcode generates the same symbols.
- `actool` — the bundle is assembled on top of an official IPA's
  `Payload/EhPanda.app`, which already carries `Assets.car`, the icons and the
  compiled `.lproj` tables; only the executable is replaced.

## Layout

- `AppExecutable/` — a minimal SwiftPM package whose executable target holds
  `App/EhPandaApp.swift`. SwiftPM produces the link command for ~1,500 objects,
  so no hand-written compile list is needed.
- `Tools/linux-build/gen_string_symbols.py` — the string-catalog generator.

## Build

```sh
swift build --product EhPanda --build-system native --destination <destination.json>
```

The destination JSON points at the Linux host toolchain, the iPhoneOS SDK and
the OpenApple macro server (the SwiftUI property wrappers are macros in the
iOS 27 SDK, and Apple ships no Linux plugin for them).

Linking needs three fixes on top of SwiftPM's command:

1. `ld64.lld` from the Swift toolchain refuses iOS; use the one shipped in the
   darwin SDK's toolset (LLD 21.1.6).
2. `-lxml2` resolves to the host's ELF `libxml2.so`; link the SDK's
   `libxml2.tbd` instead.
3. `__isPlatformVersionAtLeast` comes from `libclang_rt.ios.a`.
