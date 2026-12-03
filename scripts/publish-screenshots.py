#!/usr/bin/env python3
"""Publish downloaded App Screenshots artifacts into docs + App Store assets.

Usage:
    python3 scripts/publish-screenshots.py --input /path/to/downloaded/artifacts

The input directory is the root produced by `gh run download`, containing
`cadence-iphone-screenshots`, `cadence-ipad-screenshots`, and
`cadence-watch-screenshots` folders with light/dark subdirectories.
"""
import argparse
import shutil
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

PHONE_NAMES = {
    "home": "01-home",
    "progress": "02-progress",
    "coach": "03-coach",
    "workout": "04-strength",
    "programs": "05-programs",
    "equipment": "06-equipment",
    "settings": "07-settings",
    "find": "08-find",
}
WATCH_NAMES = {
    "home": "01-home",
    "strength": "02-strength",
    "cardio": "03-cardio",
}
WEB_SIZE = (900, 1947)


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


def publish_phone_like(input_root: Path, artifact: str, prefix: str,
                       app_store_name: str, web_assets: bool):
    family = input_root / artifact
    for appearance in ("light", "dark"):
        source_dir = family / appearance
        if not source_dir.is_dir():
            print(f"skip missing {source_dir}")
            continue
        for key, published in PHONE_NAMES.items():
            source = source_dir / f"{prefix}-{key}.png"
            if not source.is_file():
                print(f"skip missing {source}")
                continue
            if web_assets:
                webp(source, ROOT / "docs" / "assets" / appearance / f"{published}.webp",
                     WEB_SIZE)
            copy(source, ROOT / "docs" / "app-store" / "screenshots" / app_store_name
                 / appearance / f"{published}.png")


def publish_watch(input_root: Path):
    family = input_root / "cadence-watch-screenshots"
    for appearance in ("light", "dark"):
        source_dir = family / appearance
        if not source_dir.is_dir():
            print(f"skip missing {source_dir}")
            continue
        for key, published in WATCH_NAMES.items():
            source = source_dir / f"watch-{key}.png"
            if not source.is_file():
                print(f"skip missing {source}")
                continue
            webp(source, ROOT / "docs" / "assets" / "watch" / appearance
                 / f"watch-{published.split('-', 1)[1]}.webp")
            copy(source, ROOT / "docs" / "app-store" / "screenshots" / "watch"
                 / appearance / f"{published}.png")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    args = parser.parse_args()

    publish_phone_like(args.input, "cadence-iphone-screenshots", "iphone",
                       "iphone", web_assets=True)
    publish_phone_like(args.input, "cadence-ipad-screenshots", "ipad",
                       "ipad", web_assets=False)
    publish_watch(args.input)


if __name__ == "__main__":
    main()
