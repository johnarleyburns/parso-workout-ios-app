#!/usr/bin/env python3
"""Fail when a simple localizable Swift literal is absent from every catalog.

The compiler remains the source of truth for extracted keys. This lightweight
guard catches the common regression where someone adds `Text("...")`,
`Label("...")`, `Button("...")`, `alert("...")`, or `String(localized: "...")`
without syncing the catalogs. Interpolated strings are left to compiler
extraction because their `%@`/`%lld` keys cannot be reconstructed reliably here.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
ROOTS = [
    "Cadence/Cadence",
    "Cadence/Cadence Watch App Watch App",
    "CadenceWidgets",
    "CadenceWatchWidgets",
    "CadenceCore/Sources",
]
CALLS = (
    "Text|Label|Button|Section|Picker|TextField|SecureField|Toggle|Stepper|"
    "Link|navigationTitle|alert|confirmationDialog|accessibilityLabel|"
    "accessibilityHint|LocalizedStringKey"
)
PATTERN = re.compile(
    r"(?<![A-Za-z0-9_])(?:" + CALLS + r")\s*\(\s*\"((?:[^\"\\]|\\.)*)\""
)
SYMBOLS = {"+", "−", "chevron.up", "chevron.down", "trash", "custom", "D", "W"}

keys = set()
for path in ROOT.rglob("*.xcstrings"):
    if ".build" in path.parts:
        continue
    keys.update(json.loads(path.read_text()).get("strings", {}))

missing = {}
for root in ROOTS:
    for path in (ROOT / root).rglob("*.swift"):
        for number, line in enumerate(path.read_text(errors="ignore").splitlines(), 1):
            if "verbatim:" in line:
                continue
            for match in PATTERN.finditer(line):
                value = match.group(1)
                if "\\(" in value or value in SYMBOLS:
                    continue
                # Unescape the Swift literal before comparing to catalog keys.
                value = value.replace(r"\\", "\\").replace(r"\"", '"')
                value = value.replace(r"\n", "\n").replace(r"\t", "\t")
                value = re.sub(
                    r"\\u\{([0-9a-fA-F]+)\}",
                    lambda m: chr(int(m.group(1), 16)),
                    value,
                )
                if value not in keys:
                    missing.setdefault(value, []).append(f"{path.relative_to(ROOT)}:{number}")

if missing:
    print("source-localization guardrail failed:")
    for value, locations in sorted(missing.items()):
        print(f"  - {value!r} at {locations[0]}")
    print(f"  {len(missing)} localizable source literal(s) missing from the catalogs")
    sys.exit(1)

print("source-localization guardrail: every simple localizable source literal is catalogued")
