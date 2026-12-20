#!/bin/bash
# Build the iOS 18 compatible IPA on Linux. See README.md in this directory.
#
# Everything is configurable through the environment; the defaults match the
# machine the fork is built on. Required beforehand:
#   - a Darwin SDK tree (Xcode.xip extracted) and the Swift 6.4 toolchain,
#   - the runtime shims described in README.md (libtool, pkg-config, ld64.lld),
#   - an official EhPanda IPA to borrow Assets.car, icons and the .lproj tables.
set -euo pipefail

ROOT=${ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}
SWIFT_BIN=${SWIFT_BIN:-/opt/swift-6.4.3/usr/bin}
TOOLKIT=${TOOLKIT:-/root/toolkit/bin}
XCODE=${XCODE:-/root/darwin-sdk/darwin.xtoolsdk/Xcode.app/Contents/Developer}
BUNDLE=${BUNDLE:-/home/dev/.swiftpm/swift-sdks/darwin.artifactbundle}
SDK=${SDK:-$XCODE/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS27.3.sdk}
MACROS=${MACROS:-$BUNDLE/OpenAppleMacrosPlugins}
MACRO_SERVER=${MACRO_SERVER:-/root/toolkit/bin/OpenAppleMacrosServer}
COMPILER_RT=${COMPILER_RT:-$BUNDLE/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/clang/21/lib/darwin/libclang_rt.ios.a}
BASE_APP=${BASE_APP:-/root/base/Payload/EhPanda.app}
ENTITLEMENTS=${ENTITLEMENTS:-$ROOT/App/EhPanda.entitlements}
TARGET=${TARGET:-arm64-apple-ios18.0}
SDK_MARKER=${SDK_MARKER:-26.0}
OUT=${OUT:-$ROOT/.build-ios18}
APP="$OUT/EhPanda.app"

SWIFT_RESOURCES="$XCODE/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift"
PLATFORM_DEVELOPER="$XCODE/Platforms/iPhoneOS.platform/Developer"

[ -d "$BASE_APP" ] || { echo "BASE_APP not found: $BASE_APP (extract an official IPA first)" >&2; exit 1; }
mkdir -p "$OUT"

cat > "$OUT/destination.json" <<EOF
{
  "version": 1,
  "toolchain-bin-dir": "$TOOLKIT",
  "target": "$TARGET",
  "sdk": "$SDK",
  "extra-cc-flags": ["-isysroot", "$SDK", "-I$SDK/usr/include/libxml2", "-F$PLATFORM_DEVELOPER/Library/Frameworks"],
  "extra-cxx-flags": ["-F$PLATFORM_DEVELOPER/Library/Frameworks"],
  "extra-swiftc-flags": ["-resource-dir", "$SWIFT_RESOURCES", "-I", "$PLATFORM_DEVELOPER/usr/lib", "-F", "$PLATFORM_DEVELOPER/Library/Frameworks", "-Xfrontend", "-enable-cross-import-overlays", "-external-plugin-path", "$MACROS#$MACRO_SERVER"],
  "extra-linker-flags": ["-F$PLATFORM_DEVELOPER/Library/Frameworks"],
  "extra-cpp-flags": []
}
EOF

export PATH="$TOOLKIT:$PATH"
mkdir -p "$OUT/pkgconfig"
cat > "$OUT/pkgconfig/libxml-2.0.pc" <<EOF
prefix=$SDK/usr
includedir=\${prefix}/include/libxml2

Name: libxml-2.0
Version: 2.11.5
Description: libxml2 from the iOS SDK
Libs: -lxml2
Cflags: -I\${includedir}
EOF
export PKG_CONFIG_LIBDIR="$OUT/pkgconfig"

echo "==> 1/4 compiling and capturing the link command"
cd "$ROOT/AppExecutable"
"$SWIFT_BIN/swift" build --product EhPanda --build-system native \
  --destination "$OUT/destination.json" -v > "$OUT/build.log" 2>&1 || true
if ! grep -q "clang -filelist" "$OUT/build.log"; then
  echo "build failed before linking; see $OUT/build.log" >&2; tail -25 "$OUT/build.log" >&2; exit 1
fi
grep "clang -filelist" "$OUT/build.log" | tail -1 > "$OUT/link-command.txt"

echo "==> 2/4 linking"
find .build/arm64-apple-ios/debug -name "*.o" > "$OUT/objects.txt"
SDK="$SDK" COMPILER_RT="$COMPILER_RT" OUT="$OUT" python3 - <<'PY'
import os, re
out = os.environ["OUT"]; sdk = os.environ["SDK"]; rt = os.environ["COMPILER_RT"]
cmd = open(os.path.join(out, "link-command.txt")).read().strip()
cmd = re.sub(r"/tmp/TemporaryDirectory\.[^/]+/inputs-1\.LinkFileList", os.path.join(out, "objects.txt"), cmd)
cmd = re.sub(r"(^\S*clang) ", r"\1 -fuse-ld=lld -L%s/usr/lib " % sdk, cmd, count=1)
cmd = cmd.replace("-fatal_warnings", "").replace("-L/usr/lib/x86_64-linux-gnu", "")
cmd = cmd.replace("-lxml2", sdk + "/usr/lib/libxml2.tbd").replace(" -lc++", " " + sdk + "/usr/lib/libc++.tbd")
cmd = cmd.replace(sdk + "/usr/lib/libxml2.tbd", sdk + "/usr/lib/libxml2.tbd " + rt)
open(os.path.join(out, "link.sh"), "w").write("#!/bin/sh\n" + cmd + "\n")
PY
sh "$OUT/link.sh"

echo "==> 3/4 patching the executable"
"$ROOT/Tools/linux-build/patch-binary.py" .build/arm64-apple-ios/debug/EhPanda
cp .build/arm64-apple-ios/debug/EhPanda "$OUT/EhPanda.unstripped"
${LLVM_STRIP:-llvm-strip} -x .build/arm64-apple-ios/debug/EhPanda

echo "==> 4/4 assembling and signing"
rm -rf "$APP" && cp -a "$BASE_APP" "$APP"
rm -rf "$APP/Frameworks" "$APP/PlugIns"
cp .build/arm64-apple-ios/debug/EhPanda "$APP/EhPanda"
SDK_MARKER="$SDK_MARKER" python3 - <<'PY'
import os, plistlib
p = os.path.join(os.environ["OUT"], "EhPanda.app/Info.plist")
d = plistlib.load(open(p, "rb"))
d["MinimumOSVersion"] = "18.0"
plistlib.dump(d, open(p, "wb"))
print("MinimumOSVersion", d["MinimumOSVersion"])
PY
${LDID:-ldid} -S"$ENTITLEMENTS" "$APP/EhPanda"
rm -rf "$OUT/stage" && mkdir -p "$OUT/stage/Payload" && cp -a "$APP" "$OUT/stage/Payload/"
(cd "$OUT/stage" && rm -f ../EhPanda-ios18.ipa && zip -qry ../EhPanda-ios18.ipa Payload)
ls -lh "$OUT/EhPanda-ios18.ipa"
