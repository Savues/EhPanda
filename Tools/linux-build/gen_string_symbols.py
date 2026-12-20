"""为 Linux 交叉构建生成 Xcode 的 STRING_CATALOG_GENERATE_SYMBOLS 等价物。

规则按本项目实测校准：
- 主目录 Localizable 的成员挂在 LocalizedStringResource 上；其他目录（Constant）生成同名嵌套命名空间；
- 片段命名：首片段首字母小写，后续片段首字母大写，全大写片段整体降 Title Case
  （category.artist_CG -> categoryArtistCg，display_mode.minimalPlus -> displayModeMinimalPlus）；
- 占位符参数按 argNum 排序：`%#@name@` 用 substitutions[name] 的 argNum 与 formatSpecifier，
  变体文本里的 `%N$@` 补位置参数，`%arg` 视为所属替换项自身。
仅供 Linux 构建沙箱使用，不入库。
"""
import glob
import json
import os
import re

ROOT = os.environ.get("EHPANDA_SOURCES", "AppPackage/Sources")


def ident(key):
    parts = [p for p in re.split(r"[^A-Za-z0-9]+", key) if p]
    if not parts:
        return None
    out = parts[0][0].lower() + parts[0][1:]
    for p in parts[1:]:
        out += p[0].upper() + (p[1:].lower() if p.isupper() and len(p) > 1 else p[1:])
    if out[0].isdigit():
        out = "_" + out
    return out


def unit_text(value):
    if not isinstance(value, dict):
        return ""
    unit = (value.get("stringUnit") or {}).get("value")
    if unit:
        return unit
    for group in (value.get("variations") or {}).values():
        if isinstance(group, dict):
            for variant in group.values():
                text = unit_text(variant)
                if text:
                    return text
    return ""


def locale_entry(entry):
    locs = entry.get("localizations") or {}
    for lang in ("en", "en-US", "en-GB"):
        if lang in locs:
            return locs[lang]
    for value in locs.values():
        return value
    return {}


def source_value(entry):
    return unit_text(locale_entry(entry))


def type_from_specifier(spec):
    if not spec:
        return "String"
    if any(ch in spec for ch in "fgeFG"):
        return "Float"
    if any(ch in spec for ch in "diouxX"):
        return "Int"
    return "String"


def variant_texts(subs):
    texts = []
    for info in subs.values():
        for group in ((info.get("variations") or {}).values()):
            if isinstance(group, dict):
                for variant in group.values():
                    text = unit_text(variant)
                    if text:
                        texts.append(text)
    return texts


def parameters_for(entry):
    main = source_value(entry)
    subs = locale_entry(entry).get("substitutions") or {}
    slots = {}

    def next_free():
        i = 1
        while i in slots:
            i += 1
        return i

    for match in re.finditer(r"%#@([A-Za-z0-9_]+)@", main or ""):
        name = match.group(1)
        info = subs.get(name) or {}
        index = info.get("argNum") or next_free()
        slots[int(index)] = (name, type_from_specifier(info.get("formatSpecifier")))

    texts = [main or ""] + variant_texts(subs)
    for text in texts:
        for match in re.finditer(r"%([0-9]+)\$([@a-zA-Z]+)", text):
            index, spec = int(match.group(1)), match.group(2)
            if index not in slots:
                slots[index] = (None, type_from_specifier(spec))
        for match in re.finditer(r"%(?!arg)(lld|ld|d|f|@)", text):
            index = next_free()
            slots[index] = (None, type_from_specifier(match.group(1)))

    ordered = sorted(slots.items())
    params = []
    positional = 0
    for _, (label, kind) in ordered:
        if label:
            params.append((label, kind))
        else:
            positional += 1
            params.append(("_ arg%d" % positional, kind))
    return params


def signature(name, params):
    if not params:
        return "static var %s: LocalizedStringResource" % name
    rendered = ", ".join("%s: %s" % (label, kind) for label, kind in params)
    return "static func %s(%s) -> LocalizedStringResource" % (name, rendered)


def swift_literal(text):
    return text.replace("\\", "\\\\").replace('"', '\\"')


def emit_members(members, indent):
    lines = []
    for name, (key, params) in members:
        body = 'LocalizedStringResource("%s", bundle: .atURL(Bundle.module.bundleURL))' % swift_literal(key)
        single = '%s%s { %s }' % (indent, signature(name, params), body)
        if len(single) <= 118:
            lines.append(single)
            continue
        if not params:
            lines.append("%sstatic var %s: LocalizedStringResource {" % (indent, name))
        else:
            lines.append("%sstatic func %s(" % (indent, name))
            for label, kind in params:
                lines.append("%s    %s: %s," % (indent, label, kind))
            lines.append("%s) -> LocalizedStringResource {" % indent)
        lines.append("%s    %s" % (indent, body))
        lines.append("%s}" % indent)
    return lines


collected = {}
for path in glob.glob(os.path.join(ROOT, "**", "*.xcstrings"), recursive=True):
    module = os.path.relpath(path, ROOT).split(os.sep)[0]
    catalog = os.path.splitext(os.path.basename(path))[0]
    data = json.load(open(path, encoding="utf-8"))
    bucket = collected.setdefault(module, {}).setdefault(catalog, {})
    for key, entry in data.get("strings", {}).items():
        name = ident(key)
        if name:
            bucket[name] = (key, parameters_for(entry))

total = 0
for module, catalogs in sorted(collected.items()):
    lines = [
        "// 自动生成，等价于 Xcode 的 STRING_CATALOG_GENERATE_SYMBOLS（Linux 构建用，不入库）",
        "import Foundation",
        "",
        "extension LocalizedStringResource {",
    ]
    flat = sorted(catalogs.get("Localizable", {}).items())
    lines += emit_members(flat, "    ")
    for catalog, members in sorted(catalogs.items()):
        if catalog == "Localizable":
            continue
        lines.append("    enum %s {" % catalog)
        lines += emit_members(sorted(members.items()), "        ")
        lines.append("    }")
    lines.append("}")
    out = os.path.join(ROOT, module, "GeneratedStringSymbols.generated.swift")
    open(out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
    count = len(flat) + sum(len(m) for c, m in catalogs.items() if c != "Localizable")
    total += count
    print("%s: %d symbols" % (module, count))
print("TOTAL", total)
