#!/usr/bin/env python3
"""Post-link fixes for the iOS 18 build of EhPanda.

Two problems come from building with a newer SDK than the deployment target and
from a slim Xcode SDK, and both are fixed by editing the linked Mach-O:

1. The Linux clang writes the deployment target into LC_BUILD_VERSION.sdk
   instead of the real SDK version. iOS decides whether to adopt the current
   design language from that field, so a 18.0 value turns Liquid Glass off even
   on iOS 26. The SDK marker is raised to 26.0, which is the value the verified
   iOS 26 build carries.

2. Swift 6.2's Span is back-deployed through @rpath/libswiftCompatibilitySpan.dylib
   below iOS 26, and the slim SDK ships only its .tbd. The load command is made
   weak and every Span import in the chained-fixup table is marked weak_import,
   so dyld tolerates the library's absence. Nothing in the app may actually use
   those symbols on iOS 18; see the notes in this directory.

Usage: patch-binary.py <Mach-O executable>
"""
import struct
import sys

LC_BUILD_VERSION = 0x32
LC_SYMTAB = 0x2
LC_LOAD_DYLIB = 0xC
LC_LOAD_WEAK_DYLIB = 0x80000018
LC_DYLD_CHAINED_FIXUPS = 0x80000034
SDK_MARKER = 26 << 16          # 26.0.0
SPAN_MARKERS = ("CompatibilitySpan", "OutputSpan", "BorrowingIterator", "SpanV")


def walk_commands(data):
    ncmds = struct.unpack_from("<I", data, 16)[0]
    offset = 32
    for _ in range(ncmds):
        cmd, size = struct.unpack_from("<II", data, offset)
        yield offset, cmd, size
        offset += size


def patch_sdk_marker(data):
    for offset, cmd, _ in walk_commands(data):
        if cmd == LC_BUILD_VERSION:
            sdk = struct.unpack_from("<I", data, offset + 16)[0]
            if sdk < SDK_MARKER:
                struct.pack_into("<I", data, offset + 16, SDK_MARKER)
                return True
    return False


def weak_link_compat_dylib(data):
    patched = 0
    for offset, cmd, size in walk_commands(data):
        if cmd != LC_LOAD_DYLIB:
            continue
        name_offset = struct.unpack_from("<I", data, offset + 8)[0]
        name = bytes(data[offset + name_offset:offset + size]).split(b"\0")[0].decode()
        if "swiftCompatibilitySpan" in name:
            struct.pack_into("<I", data, offset, LC_LOAD_WEAK_DYLIB)
            patched += 1
    return patched


def weak_span_imports(data):
    fixups = None
    for offset, cmd, _ in walk_commands(data):
        if cmd == LC_DYLD_CHAINED_FIXUPS:
            fixups = struct.unpack_from("<II", data, offset + 8)
    if not fixups:
        return 0

    base = fixups[0]
    _, _, imports_offset, symbols_offset, count, fmt, _ = struct.unpack_from("<7I", data, base)
    patched = 0
    for index in range(count):
        if fmt == 1:
            entry = base + imports_offset + index * 4
            value = struct.unpack_from("<I", data, entry)[0]
            weak = (value >> 8) & 1
            name_offset = (value >> 9) & 0x7FFFFF
        elif fmt == 3:
            entry = base + imports_offset + index * 8
            value = struct.unpack_from("<I", data, entry)[0]
            weak = (value >> 16) & 1
            name_offset = (value >> 17) & 0x7FFF
        else:
            continue
        start = base + symbols_offset + name_offset
        name = bytes(data[start:data.index(b"\0", start)]).decode(errors="replace")
        if weak or not any(marker in name for marker in SPAN_MARKERS):
            continue
        struct.pack_into("<I", data, entry, value | (1 << (8 if fmt == 1 else 16)))
        patched += 1
    return patched


def main():
    if len(sys.argv) != 2:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    path = sys.argv[1]
    data = bytearray(open(path, "rb").read())
    if struct.unpack_from("<I", data, 0)[0] != 0xFEEDFACF:
        print("not a 64-bit little-endian Mach-O", file=sys.stderr)
        return 2
    print("sdk marker raised:", patch_sdk_marker(data))
    print("compat dylib weak-linked:", weak_link_compat_dylib(data))
    print("span imports weak-linked:", weak_span_imports(data))
    open(path, "wb").write(data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
