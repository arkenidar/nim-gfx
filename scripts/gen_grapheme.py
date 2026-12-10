#!/usr/bin/env python3
"""Generate src/ui/grapheme_data.nim from Unicode 16.0.0 data files.

Usage:
  python3 scripts/gen_grapheme.py [GRAPHEME_BREAK_PROPERTY] [EMOJI_DATA]
                                  [DERIVED_CORE_PROPERTIES] [OUT]

Reads GraphemeBreakProperty.txt, emoji-data.txt, and DerivedCoreProperties.txt
and emits a Nim module with the UAX #29 extended-grapheme-cluster property
tables (sorted codepoint ranges).
"""
import sys

GCB_PROPS = [
    "Control", "CR", "LF", "Extend", "ZWJ", "Regional_Indicator",
    "Prepend", "SpacingMark", "L", "V", "T", "LV", "LVT",
]
# nim identifier -> (source file tag, property name)
EMOJI_PROPS = [("extPicto", "Extended_Pictographic")]
# Indic Conjunct Break values (from DerivedCoreProperties.txt, property "InCB")
INCB_VALUES = ["Consonant", "Linker", "Extend"]

NIM_NAMES = {
    "Control": "gcbControl", "CR": "gcbCR", "LF": "gcbLF", "Extend": "gcbExtend",
    "ZWJ": "gcbZWJ", "Regional_Indicator": "gcbRegionalIndicator",
    "Prepend": "gcbPrepend", "SpacingMark": "gcbSpacingMark",
    "L": "gcbL", "V": "gcbV", "T": "gcbT", "LV": "gcbLV", "LVT": "gcbLVT",
}
INCB_NAMES = {"Consonant": "incbConsonant", "Linker": "incbLinker",
              "Extend": "incbExtend"}


def parse_props(path, wanted):
    out = {p: [] for p in wanted}
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            parts = [p.strip() for p in line.split(";")]
            if len(parts) < 2:
                continue
            cps, prop = parts[0], parts[1]
            if prop not in wanted:
                continue
            if ".." in cps:
                a, b = cps.split("..")
                lo, hi = int(a, 16), int(b, 16)
            else:
                lo = hi = int(cps, 16)
            out[prop].append((lo, hi))
    for p in out:
        out[p].sort()
    return out


def parse_incb(path, wanted):
    out = {p: [] for p in wanted}
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            parts = [p.strip() for p in line.split(";")]
            if len(parts) < 3 or parts[1] != "InCB":
                continue
            cps, value = parts[0], parts[2]
            if value not in wanted:
                continue
            if ".." in cps:
                a, b = cps.split("..")
                lo, hi = int(a, 16), int(b, 16)
            else:
                lo = hi = int(cps, 16)
            out[value].append((lo, hi))
    for v in out:
        out[v].sort()
    return out


def emit(out, gcb, emoji, incb):
    lines = [
        "# src/ui/grapheme_data.nim — GENERATED. Do not edit.",
        "# Regenerate: python3 scripts/gen_grapheme.py",
        "# Source: Unicode 16.0.0 GraphemeBreakProperty.txt + emoji-data.txt +",
        "#         DerivedCoreProperties.txt (InCB).",
        "# (UAX #29 extended-grapheme-cluster property ranges; codepoints inclusive).",
        "",
    ]
    for prop in GCB_PROPS:
        ranges = gcb[prop]
        lines.append(f"const {NIM_NAMES[prop]}* = [")
        for lo, hi in ranges:
            lines.append(f"  ({lo}'i32, {hi}'i32),")
        lines.append("]")
        lines.append("")
    for nid, prop in EMOJI_PROPS:
        ranges = emoji[prop]
        lines.append(f"const {nid}* = [")
        for lo, hi in ranges:
            lines.append(f"  ({lo}'i32, {hi}'i32),")
        lines.append("]")
        lines.append("")
    for value in INCB_VALUES:
        ranges = incb[value]
        lines.append(f"const {INCB_NAMES[value]}* = [")
        for lo, hi in ranges:
            lines.append(f"  ({lo}'i32, {hi}'i32),")
        lines.append("]")
        lines.append("")
    with open(out, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def main():
    gbp = sys.argv[1] if len(sys.argv) > 1 else \
        "/usr/share/texlive/texmf-dist/tex/generic/unicode-data/GraphemeBreakProperty.txt"
    emoji = sys.argv[2] if len(sys.argv) > 2 else \
        "/usr/share/texlive/texmf-dist/tex/generic/unicode-data/emoji-data.txt"
    dcp = sys.argv[3] if len(sys.argv) > 3 else "/tmp/DerivedCoreProperties.txt"
    out = sys.argv[4] if len(sys.argv) > 4 else "src/ui/grapheme_data.nim"
    gcb = parse_props(gbp, set(GCB_PROPS))
    em = parse_props(emoji, set(p for _, p in EMOJI_PROPS))
    incb = parse_incb(dcp, set(INCB_VALUES))
    emit(out, gcb, em, incb)
    print(f"wrote {out}")


if __name__ == "__main__":
    main()

