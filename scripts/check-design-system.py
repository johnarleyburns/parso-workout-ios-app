#!/usr/bin/env python3
"""Design-system ratchet for the Cladiron SwiftUI sources.

Hard guards (no baseline):
  * no text shrinking with minimumScaleFactor
  * no raw fixed-point font on Text (icons may keep an explicit glyph size)
  * no fixed height on Text/TextField/SecureField/Button/Label chains

Ratchet:
  * each file may not add raw .font(...) calls or a new distinct system text
    size beyond its committed baseline; new files must stay within
    LayoutMetrics.maxTypeRolesPerPage (3) and use the shared type tokens.

Run with --write-baseline after an intentional, reviewed reduction. The
baseline may only shrink for an existing file.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "Cadence" / "Cadence"
WATCH = ROOT / "Cadence" / "Cadence Watch App Watch App"
BASELINE = ROOT / "scripts" / "design-ratchet-baseline.json"

# Files that are allowed to declare the raw sizes behind the type tokens.
TOKEN_FILES = {
    "Cadence/Cadence/Shared/CadenceType.swift",
    "Cadence/Cadence/Shared/ScaledSystemFont.swift",
    "Cadence/Cadence Watch App Watch App/WatchType.swift",
}

STYLE_SIZES = {
    "largeTitle": 34,
    "title": 28,
    "title2": 22,
    "title3": 20,
    "headline": 17,
    "body": 17,
    "callout": 16,
    "subheadline": 15,
    "footnote": 13,
    "caption": 12,
    "caption2": 11,
}

FONT_RE = re.compile(r"\.font\(([^\n]*)\)")
STYLE_RE = re.compile(r"\.(largeTitle|title2|title3|title|headline|body|callout|subheadline|footnote|caption2|caption)\b")
SYSTEM_SIZE_RE = re.compile(r"\.system\(\s*size\s*:\s*([0-9.]+)")
TEXT_TRIGGER = re.compile(r"\b(Text|TextField|SecureField|Button|Label|Toggle|Stepper)\b")


def swift_files() -> list[pathlib.Path]:
    return sorted(list(APP.rglob("*.swift")) + list(WATCH.rglob("*.swift")))


def rel(path: pathlib.Path) -> str:
    return path.relative_to(ROOT).as_posix()


def file_profile(path: pathlib.Path) -> dict[str, int]:
    text = path.read_text()
    sizes: set[float] = set()
    raw_font_calls = len(re.findall(r"\.font\(", text))
    for match in FONT_RE.finditer(text):
        body = match.group(1)
        for style in STYLE_RE.findall(body):
            sizes.add(float(STYLE_SIZES[style]))
        for raw in SYSTEM_SIZE_RE.findall(body):
            try:
                sizes.add(float(raw))
            except ValueError:
                pass
    return {"fontCalls": raw_font_calls, "distinctSizes": len(sizes)}


def hard_violations(path: pathlib.Path) -> list[str]:
    text = path.read_text()
    lines = text.splitlines()
    name = rel(path)
    errors: list[str] = []
    if "minimumScaleFactor" in text:
        errors.append(f"{name}: text shrinking via minimumScaleFactor is forbidden")
    if name in TOKEN_FILES:
        return errors

    for index, line in enumerate(lines):
        if ".font(.system(size:" not in line:
            continue
        previous = next((lines[i].strip() for i in range(index - 1, -1, -1) if lines[i].strip()), "")
        if "Image(" in previous or "Label(" in previous:
            continue
        errors.append(f"{name}:{index + 1}: raw fixed-point text font; use CadenceType/WatchType")

    for index, line in enumerate(lines):
        if ".frame(height:" not in line and not re.search(r"\.frame\([^\n]*height:", line):
            continue
        previous = next((lines[i].strip() for i in range(index - 1, -1, -1) if lines[i].strip()), "")
        if not TEXT_TRIGGER.search(previous):
            continue
        if any(token in previous for token in ("Image(", "Circle", "Rectangle", "Color", "Chart", "ProgressView")):
            continue
        errors.append(f"{name}:{index + 1}: fixed text/field/button height; use minHeight")
    return errors


def load_baseline() -> dict[str, dict[str, int]]:
    if not BASELINE.exists():
        return {}
    return json.loads(BASELINE.read_text())


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write-baseline", action="store_true")
    args = parser.parse_args()

    profiles = {rel(path): file_profile(path) for path in swift_files()}
    if args.write_baseline:
        BASELINE.write_text(json.dumps(profiles, indent=2, sort_keys=True) + "\n")
        print(f"design ratchet baseline written: {len(profiles)} Swift files")
        return 0

    baseline = load_baseline()
    errors = []
    for path in swift_files():
        name = rel(path)
        errors.extend(hard_violations(path))
        # Token files are the one place raw sizes live by design; their own
        # growth is reviewed with the token, not ratcheted like call sites.
        if name in TOKEN_FILES:
            continue
        profile = profiles[name]
        limit = baseline.get(name)
        if limit is None:
            if profile["distinctSizes"] > 3:
                errors.append(f"{name}: new file uses {profile['distinctSizes']} text sizes (max 3)")
            continue
        if profile["fontCalls"] > limit["fontCalls"]:
            errors.append(f"{name}: raw .font call count grew {limit['fontCalls']} -> {profile['fontCalls']}")
        if profile["distinctSizes"] > limit["distinctSizes"]:
            errors.append(f"{name}: distinct text sizes grew {limit['distinctSizes']} -> {profile['distinctSizes']}")

    if errors:
        print("design-system guardrail failed:", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1
    print("design-system guardrail: no text shrinking, raw text sizes, or type-scale regressions")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
