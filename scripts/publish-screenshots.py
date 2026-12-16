#!/usr/bin/env python3
"""Publish downloaded App Screenshots artifacts into docs + App Store assets.

Usage:
    python3 scripts/publish-screenshots.py --input /path/to/downloaded/artifacts --language en|de|zh-Hans
        [--family all|iphone|ipad|watch] [--appearance both|light|dark] [--keys home,workout]

The input directory is the root produced by `gh run download`, containing
`cadence-iphone-<language>-screenshots`, `cadence-ipad-<language>-screenshots`,
and `cadence-watch-<language>-screenshots` folders with light/dark
subdirectories. Older English artifacts without the language suffix are also
accepted.
"""
import argparse
import shutil
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

PHONE_NAMES = {
    "home": "01-home",
    "progress": "02-progress",
    "workout": "04-strength",
    "programs": "05-programs",
    "equipment": "06-equipment",
    "settings": "07-settings",
    "find": "08-find",
    "howto": "09-howto",
    "muscles": "10-muscles",
}
WATCH_NAMES = {
    # The App Store Watch slot still uses the single cardio shot; the website
    # uses the full set to tell the standalone-watch story.
    "cardio": ("01-cardio", "watch-cardio"),
    "home": ("watch-home", "watch-home"),
    "strength": ("watch-strength", "watch-strength"),
    "rest": ("watch-rest", "watch-rest"),
    "howto": ("watch-howto", "watch-howto"),
    "intervals": ("watch-intervals", "watch-intervals"),
}
WEB_SIZE = (900, 1947)
WEB_IPAD_SIZE = (1200, 1600)


def webp(source: Path, destination: Path, size=None):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(source) as image:
        image = image.convert("RGB")
        if size:
            image = image.resize(size, Image.LANCZOS)
        image.save(destination, "WEBP", quality=88, method=6)
    print(f"web  {destination.relative_to(ROOT)}")


def copy(source: Path, destination: Path):
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
    print(f"copy {destination.relative_to(ROOT)}")


LANGUAGE_SLUGS = {
    "en": "en",
    "de": "de",
    "zh-Hans": "zh-hans",
    "zh-Hant": "zh-hant",
    "es": "es",
    "fr": "fr",
    "nl": "nl",
    "pt-BR": "pt-br",
    "en-GB": "en-gb",
}


def asset_root(language: str, app_store: bool = False) -> Path:
    base = ROOT / "docs" / "app-store" / "screenshots" if app_store else ROOT / "docs" / "assets"
    slug = LANGUAGE_SLUGS.get(language, language.lower())
    if slug != "en":
        base = base / slug
    return base


def artifact_dir(input_root: Path, family: str, language: str) -> Path:
    for name in (f"cadence-{family}-{language}-screenshots",
                 f"cadence-{family}-screenshots"):
        candidate = input_root / name
        if candidate.is_dir():
            return candidate
    return input_root / f"cadence-{family}-{language}-screenshots"


def selected_keys(names: dict, requested: list[str] | None) -> list[str]:
    if not requested:
        return list(names)
    unknown = sorted(set(requested) - set(names))
    if unknown:
        raise SystemExit(f"unknown --keys: {', '.join(unknown)}")
    return requested


def publish_phone_like(input_root: Path, family: str, prefix: str,
                       app_store_name: str, language: str, web_assets: bool,
                       web_subdir: str | None = None,
                       web_size: tuple[int, int] = WEB_SIZE,
                       appearances: tuple[str, ...] = ("light", "dark"),
                       keys: list[str] | None = None):
    family_root = artifact_dir(input_root, family, language)
    web_family = asset_root(language) / web_subdir if web_subdir else asset_root(language)
    for appearance in appearances:
        source_dir = family_root / appearance
        if not source_dir.is_dir():
            print(f"skip missing {source_dir}")
            continue
        for key in selected_keys(PHONE_NAMES, keys):
            published = PHONE_NAMES[key]
            source = source_dir / f"{prefix}-{key}.png"
            if not source.is_file():
                print(f"skip missing {source}")
                continue
            if web_assets:
                webp(source, web_family / appearance / f"{published}.webp",
                     web_size)
            copy(source, asset_root(language, app_store=True) / app_store_name
                 / appearance / f"{published}.png")
        if keys is None:
            # Full-interface catalogue: every real SwiftUI screen, named by its
            # source view so the website reconciles 1:1 against code.
            full_dir = source_dir / "full"
            if full_dir.is_dir():
                for source in sorted(full_dir.glob("*.png")):
                    webp(source, web_family / appearance / "full" / f"{source.stem}.webp",
                         web_size)


def publish_watch(input_root: Path, language: str,
                  appearances: tuple[str, ...] = ("light", "dark"),
                  keys: list[str] | None = None):
    family = artifact_dir(input_root, "watch", language)
    for appearance in appearances:
        source_dir = family / appearance
        if not source_dir.is_dir():
            # The Watch UI is dark-first. A dark-only capture run still has to
            # fill the website's light slots, or light mode shows a broken
            # image.
            if appearance == "light" and (family / "dark").is_dir():
                source_dir = family / "dark"
            else:
                print(f"skip missing {source_dir}")
                continue
        for key in selected_keys(WATCH_NAMES, keys):
            published, web_name = WATCH_NAMES[key]
            source = source_dir / f"watch-{key}.png"
            # The Watch workout UI is dark-first. A light-appearance launch on
            # a hosted simulator can still be on the app icon when the capture
            # fires, so reuse the real dark frame for those workout screens.
            if key in ("strength", "rest") and appearance == "light":
                dark = family / "dark" / f"watch-{key}.png"
                if dark.is_file():
                    source = dark
            if not source.is_file():
                print(f"skip missing {source}")
                continue
            webp(source, asset_root(language) / "watch" / appearance
                 / f"{web_name}.webp")
            copy(source, asset_root(language, app_store=True) / "watch"
                 / appearance / f"{published}.png")
        if keys is None:
            # Full-interface catalogue: every real Watch SwiftUI screen, named
            # by its source view so the website reconciles 1:1 against code.
            full_dir = source_dir / "full"
            if full_dir.is_dir():
                for source in sorted(full_dir.glob("*.png")):
                    webp(source, asset_root(language) / "watch" / appearance
                         / "full" / f"{source.stem}.webp")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--language", choices=sorted(LANGUAGE_SLUGS), default="en")
    parser.add_argument("--family", choices=["all", "iphone", "ipad", "watch"],
                        default="all")
    parser.add_argument("--appearance", choices=["both", "light", "dark"],
                        default="both")
    parser.add_argument("--keys",
                        help="comma-separated capture keys, e.g. home,workout or rest")
    args = parser.parse_args()
    appearances = (("light", "dark") if args.appearance == "both"
                   else (args.appearance,))
    keys = [key.strip() for key in args.keys.split(",") if key.strip()] if args.keys else None

    if args.family in ("all", "iphone"):
        publish_phone_like(args.input, "iphone", "iphone", "iphone",
                           args.language, web_assets=True,
                           appearances=appearances, keys=keys)
    if args.family in ("all", "ipad"):
        publish_phone_like(args.input, "ipad", "ipad", "ipad",
                           args.language, web_assets=True,
                           web_subdir="ipad", web_size=WEB_IPAD_SIZE,
                           appearances=appearances, keys=keys)
    if args.family in ("all", "watch"):
        publish_watch(args.input, args.language,
                      appearances=appearances, keys=keys)


if __name__ == "__main__":
    main()
