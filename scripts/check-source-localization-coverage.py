#!/usr/bin/env python3
"""Fail when a simple localizable Swift literal is absent from its target catalog.

The compiler remains the source of truth for extracted keys. This lightweight
guard catches the common regression where someone adds `Text("...")`,
`Label("...")`, `Button("...")`, `alert("...")` without syncing the catalog for
that target. Interpolated strings are left to compiler extraction because their
`%@`/`%lld` keys cannot be reconstructed reliably here.

Catalogs are matched per target (phone, Watch, widgets, package modules), not as
one repository-wide union: a key added only to the Watch catalog does not
localize a phone label that reads the same English text.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
TARGETS = [
    ("Cadence/Cadence", ["Cadence/Cadence"]),
    ("Cadence/Cadence Watch App Watch App", ["Cadence/Cadence Watch App Watch App"]),
    ("CadenceWidgets", ["CadenceWidgets"]),
    ("CadenceWatchWidgets", ["CadenceWatchWidgets"]),
    ("CadenceCore/Sources/CadenceCore", ["CadenceCore/Sources/CadenceCore"]),
    ("CadenceCore/Sources/CadenceFeatures", ["CadenceCore/Sources/CadenceFeatures"]),
    ("CadenceCore/Sources/CadencePhoneFeatures", ["CadenceCore/Sources/CadenceFeatures"]),
    ("CadenceCore/Sources/CadenceWorkoutFeatures", ["CadenceCore/Sources/CadenceFeatures"]),
    ("CadenceCore/Sources/CadencePlanning", [
        "CadenceCore/Sources/CadenceCore", "CadenceCore/Sources/CadenceFeatures"
    ]),
    ("CadenceCore/Sources/CadencePortability", [
        "CadenceCore/Sources/CadenceCore", "CadenceCore/Sources/CadenceFeatures"
    ]),
    ("CadenceCore/Sources/CadenceExerciseImages", ["CadenceCore/Sources/CadenceFeatures"]),
    ("CadenceCore/Sources/CadenceYogaMedia", ["CadenceCore/Sources/CadenceFeatures"]),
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


def catalog_keys(directory: str) -> set[str]:
    keys: set[str] = set()
    for path in (ROOT / directory).rglob("*.xcstrings"):
        if ".build" in path.parts:
            continue
        keys.update(json.loads(path.read_text()).get("strings", {}))
    return keys


missing = {}
for source_root, catalog_roots in TARGETS:
    keys: set[str] = set()
    for catalog_root in catalog_roots:
        keys.update(catalog_keys(catalog_root))
    for path in (ROOT / source_root).rglob("*.swift"):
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
                    missing.setdefault(value, []).append(
                        f"{path.relative_to(ROOT)}:{number} (target {source_root})"
                    )

if missing:
    print("source-localization guardrail failed:")
    for value, locations in sorted(missing.items()):
        print(f"  - {value!r} at {locations[0]}")
    print(f"  {len(missing)} localizable source literal(s) missing from their target catalogs")
    sys.exit(1)

print("source-localization guardrail: every simple localizable source literal is catalogued")
