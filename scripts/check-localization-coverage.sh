#!/usr/bin/env bash
# Localization guardrail. Every String Catalog key must have a non-empty value
# in every shipped locale (Xcode silently falls back to English otherwise),
# keys whose English varies by plural must vary by plural in every locale, no
# key may be stale, and hand-built English plurals (`n == 1 ? "" : "s"`) may not
# come back. The DB++ exercise-name sidecar must cover every locale too.
# Keys come from the compiler: run scripts/sync-localization-catalogs.sh.
# The languages are the ones in languages.json; the App Store text, the website and
# everything else are held to the same list by check-language-coverage.py.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

python3 - <<'PY'
import collections, json, pathlib, re, sys

locales = [l["app"] for l in json.loads(pathlib.Path("languages.json").read_text())["languages"] if l["app"] != "en"]
# Every catalog in the repository, so a new target cannot be forgotten.
catalogs = sorted(str(p) for p in pathlib.Path(".").glob("**/*.xcstrings")
                  if ".build" not in p.parts and "DerivedData" not in p.parts)
errors = []

def units(loc):
    if not loc:
        return []
    if "stringUnit" in loc:
        return [loc["stringUnit"]]
    if "stringSet" in loc:
        s = loc["stringSet"]
        return [{"state": s.get("state"), "value": v} for v in s.get("values", [])]
    plural = loc.get("variations", {}).get("plural", {})
    return [v.get("stringUnit", {}) for v in plural.values()]

def is_plural(loc):
    return bool(loc and loc.get("variations", {}).get("plural"))

placeholder_re = re.compile(r"%(?:\d+\$)?(?:@|lld|ld|d|\.\d+f|f|s)|%%")

def placeholders(text):
    return collections.Counter(re.sub(r"%(\d+)\$", "%", token)
                               for token in placeholder_re.findall(text or ""))

# Names, units and abbreviations that are the same in every language. Anything else
# that reads exactly like the English in Chinese was copied, not translated.
SAME_EVERYWHERE = {"Cladiron", "GPS", "RPE", "RIR", " RIR", "RPE %lld", "RPE / RIR", "Quick Talk", "iPhone", "Apple Watch",
                   "App Store", "iCloud", "parso.guru", "© 2026 Parso Consulting", "Bundle ID", "DUP", "HIIT", "REHIT",
                   "SIT (Wingate)", "Gibala", "Gillen", "Tabata", "Brzycki", "Epley", "Garmin FIT", "CFBundleDisplayName"}

def copied(locs, key):
    english = [u.get("value") for u in units(locs.get("en"))] or [key]
    if not re.search(r"[A-Za-z]{3}", placeholder_re.sub("", english[-1])):
        return False
    return all([u.get("value") for u in units(locs.get(l))][-1:] == english[-1:] for l in ("zh-Hans", "zh-Hant"))

total = 0
for path in catalogs:
    p = pathlib.Path(path)
    if not p.is_file():
        errors.append(f"missing catalog: {path}")
        continue
    data = json.loads(p.read_text())
    for key, entry in data.get("strings", {}).items():
        if entry.get("extractionState") == "stale":
            errors.append(f"{path}: stale key {key!r}")
            continue
        if entry.get("shouldTranslate") is False:
            continue
        total += 1
        locs = entry.get("localizations", {})
        if key not in SAME_EVERYWHERE and copied(locs, key):
            errors.append(f"{path}: {key!r} is still English in every language")
        english_plural = is_plural(locs.get("en"))
        for locale in locales:
            us = units(locs.get(locale))
            if not us or any(not (u.get("value") or "").strip() for u in us):
                errors.append(f"{path}: {key!r} missing {locale}")
            elif any(u.get("state") not in ("translated", "needs_review") for u in us):
                errors.append(f"{path}: {key!r} has an unexpected {locale} state")
            elif english_plural and not is_plural(locs.get(locale)):
                errors.append(f"{path}: {key!r} varies by plural in English but not in {locale}")
            for unit in us:
                if placeholders(unit.get("value")) != placeholders(key):
                    errors.append(f"{path}: {key!r} changes its placeholders in {locale}")

sidecar = json.loads(pathlib.Path("CadenceCore/Sources/CadenceCore/Resources/exercise-names.i18n.json").read_text())
for name, values in sidecar.items():
    missing = [l for l in ["en"] + locales if l not in values]
    if missing:
        errors.append(f"exercise-names sidecar: {name!r} missing {', '.join(missing)}")

hand_plurals = []
for root in ("Cadence/Cadence", "Cadence/Cadence Watch App Watch App", "CadenceWidgets",
             "CadenceWatchWidgets", "CadenceCore/Sources"):
    for path in pathlib.Path(root).rglob("*.swift"):
        for n, line in enumerate(path.read_text(errors="ignore").splitlines(), 1):
            if re.search(r'==\s*1\s*\?\s*"', line):
                hand_plurals.append(f"{path}:{n}")
for hit in hand_plurals:
    errors.append(f"hand-built English plural (use a catalog plural instead): {hit}")

if errors:
    print("localization guardrail failed:")
    print("\n".join(f"  - {e}" for e in errors[:200]))
    if len(errors) > 200:
        print(f"  … and {len(errors) - 200} more")
    sys.exit(1)
print(f"localization guardrail: {len(catalogs)} catalogs, {total} keys, {len(locales) + 1} locales, {len(sidecar)} DB++ names")
PY

python3 "$ROOT/scripts/check-source-localization-coverage.py"
python3 "$ROOT/scripts/check-literal-localization.py"
python3 "$ROOT/scripts/check-app-text.py"
exec python3 "$ROOT/scripts/check-language-coverage.py"
