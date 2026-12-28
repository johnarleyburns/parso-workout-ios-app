#!/usr/bin/env python3
"""No language may be missing anywhere.

languages.json is the one list. This fails when the Xcode project, the yoga data,
the App Store text, the website or the screenshot tools do not cover all of it.
String Catalogs are checked against the same list by check-localization-coverage.sh.
"""
import importlib.util
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LANGUAGES = json.loads((ROOT / "languages.json").read_text())["languages"]
APP = [l["app"] for l in LANGUAGES]
TRANSLATED = [code for code in APP if not code.startswith("en")]
STORE_LIMITS = {"name": 30, "subtitle": 30, "keywords": 100, "promotionalText": 170, "description": 4000,
                "supporterName": 30, "supporterDescription": 45}
STORE_FIELDS = [*STORE_LIMITS, "supportUrl", "marketingUrl", "privacyPolicyUrl"]


def xcode_project(errors):
    text = (ROOT / "Cadence/Cadence.xcodeproj/project.pbxproj").read_text()
    regions = re.search(r"knownRegions = \((.*?)\);", text, re.S).group(1)
    found = {r.strip().strip('"') for r in regions.split(",") if r.strip()} - {"Base"}
    if found != set(APP):
        errors.append(f"app: Xcode knownRegions differ from languages.json: {sorted(found ^ set(APP))}")


def yoga(errors):
    data = json.loads((ROOT / "CadenceCore/Sources/CadenceCore/Resources/free-yoga-db-plusplus.json").read_text())
    for pose, record in data["poses"].items() if isinstance(data["poses"], dict) else enumerate(data["poses"]):
        for field in ("localizedNames", "localizedInstructions"):
            for code in TRANSLATED:
                if not record.get(field, {}).get(code):
                    errors.append(f"app: yoga pose {pose} has no {field} in {code}")


def pictures(errors):
    captions = json.loads((ROOT / "marketing/pictures/captions.json").read_text())
    for code in APP:
        for key, english in captions["en"].items():
            text = captions.get(code, {}).get(key, "")
            if not text.strip():
                errors.append(f"App Store: picture {key} has no caption in {code}")
            elif code in TRANSLATED and text == english:
                errors.append(f"App Store: picture {key} is still English in {code}")


def store(errors):
    english = json.loads((ROOT / "marketing/en-US.json").read_text())["description"]
    seen = {}
    for language in LANGUAGES:
        if not language["store"]:
            errors.append(f"App Store: {language['app']} has no store language")
            continue
        path = ROOT / "marketing" / f"{language['store'][0]}.json"
        if not path.is_file():
            errors.append(f"App Store: {path.relative_to(ROOT)} is missing")
            continue
        data = json.loads(path.read_text())
        label = path.name
        for field in STORE_FIELDS:
            if not str(data.get(field, "")).strip():
                errors.append(f"App Store: {label} has no {field}")
        for field, limit in STORE_LIMITS.items():
            if len(data.get(field, "")) > limit:
                errors.append(f"App Store: {label} {field} is {len(data[field])} characters, limit {limit}")
        if " " in data.get("keywords", ""):
            errors.append(f"App Store: {label} keywords contain spaces")
        text = data.get("description", "")
        # The same sections and the same features in every language.
        if text.count("\n\n") != english.count("\n\n"):
            errors.append(f"App Store: {label} description has different sections from English")
        listed_here, listed_english = ([part.count("\n- ") for part in t.split("\n\n")[1:5]] for t in (text, english))
        if listed_here != listed_english:
            errors.append(f"App Store: {label} lists {listed_here} features, English {listed_english}")
        site = f"/parso-workout-ios-app/{language['site']}/" if language["site"] else "/parso-workout-ios-app/"
        if not data.get("marketingUrl", "").endswith(site) or site + "privacy.html" not in data.get("privacyPolicyUrl", ""):
            errors.append(f"App Store: {label} links to another language's website")
        if text in seen:
            errors.append(f"App Store: {label} is the same text as {seen[text]}")
        seen[text] = label
    listed = {l["store"][0] for l in LANGUAGES if l["store"]}
    for path in (ROOT / "marketing").glob("*.json"):
        if path.stem not in listed:
            errors.append(f"App Store: {path.relative_to(ROOT)} is not in languages.json")


def website(errors):
    spec = importlib.util.spec_from_file_location("build_site", ROOT / "scripts/build-site.py")
    site = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(site)
    errors.extend(site.problems())


def screenshot_tools(errors):
    workflow = (ROOT / ".github/workflows/ipad-screenshots.yml").read_text()
    choices = re.search(r"language:.*?options: \[(.*?)\]", workflow, re.S).group(1)
    sources = {"ipad-screenshots.yml": {c.strip() for c in choices.split(",")}}
    for name in ("generate-ipad-screenshots.sh", "generate-watch-screenshots.sh"):
        case = re.search(r'case "\$language" in(.*?)esac', (ROOT / "scripts" / name).read_text(), re.S).group(1)
        sources[name] = set(re.findall(r"^\s*([A-Za-z-]+)\)", case, re.M))
    for name, found in sources.items():
        for code in APP:
            if code not in found:
                errors.append(f"screenshots: {name} cannot capture {code}")


# "70% of" is text, not a placeholder, so a space after % never counts.
PLACEHOLDER = re.compile(r"%(?:(\d+)\$)?[-+0#]*\d*(?:\.\d+)?(hh?|ll?|q|z)?([@diufegsc])")


def placeholders(text):
    """What each argument is read as, by its position."""
    found, unnumbered = {}, 0
    for number, length, kind in PLACEHOLDER.findall(text.replace("%%", "")):
        if not number:
            unnumbered += 1
        found[int(number or unnumbered)] = "text" if kind in "@s" else "decimal" if kind in "feg" else f"number {length}"
    return found


def units(node):
    """Every text of a translation, plural forms included."""
    if isinstance(node, dict):
        if "stringUnit" in node:
            yield node["stringUnit"].get("value", "")
        for key, child in node.items():
            if key != "stringUnit":
                yield from units(child)


def app_placeholders(errors):
    """A number read as text crashes the app, so a translation that moves its
    placeholders has to number them (%2$@)."""
    for path in sorted(ROOT.glob("Cadence*/**/*.xcstrings")):
        if ".build" in path.parts:
            continue
        for key, entry in json.loads(path.read_text())["strings"].items():
            wanted = placeholders(key)
            for code, translation in entry.get("localizations", {}).items():
                for text in units(translation):
                    if any(wanted.get(at) != kind for at, kind in placeholders(text).items()):
                        errors.append(f"app: {path.relative_to(ROOT)} {code} has other placeholders than {key!r}: {text!r}")


def main():
    errors = []
    for check in (app_placeholders, xcode_project, yoga, store, pictures, website, screenshot_tools):
        check(errors)
    if errors:
        print("language coverage guardrail failed:")
        print("\n".join(f"  - {e}" for e in errors[:100]))
        if len(errors) > 100:
            print(f"  … and {len(errors) - 100} more")
        return 1
    print(f"language coverage guardrail: {len(APP)} languages in the app, App Store text and website")
    return 0


if __name__ == "__main__":
    sys.exit(main())
