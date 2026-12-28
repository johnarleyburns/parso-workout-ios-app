#!/usr/bin/env python3
"""Puts a caption above each App Store screen.

Usage:
    python3 scripts/compose-store-pictures.py --input /path/to/downloaded/artifacts [--language en|all]

The input holds the `cadence-iphone-<language>-screenshots` and
`cadence-ipad-<language>-screenshots` folders of an App Screenshots run with
`store_pictures` on. The screens are never retouched: they are only scaled down
under the caption from marketing/pictures/captions.json.
Needs the fonts Inter and Noto Sans CJK.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
CAPTIONS = json.loads((ROOT / "marketing/pictures/captions.json").read_text())
LANGUAGES = [entry["app"] for entry in json.loads((ROOT / "languages.json").read_text())["languages"]]
ORDER = ["home", "workout", "science", "run", "muscles", "race", "yoga", "privacy"]
LATIN = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
CJK = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
CJK_INDEX = {"zh-Hans": "Noto Sans CJK SC", "zh-Hant": "Noto Sans CJK TC"}
TOP, BOTTOM = (6, 46, 26), (18, 108, 62)
# family: caption band, screen width, corner radius and largest font, as shares of the picture
LAYOUT = {"iphone": (0.215, 0.775, 0.062, 0.088), "ipad": (0.165, 0.795, 0.022, 0.062)}


def font(language: str, size: int) -> ImageFont.FreeTypeFont:
    wanted = CJK_INDEX.get(language)
    if not wanted:
        return ImageFont.truetype(LATIN, size)
    for index in range(10):
        face = ImageFont.truetype(CJK, size, index=index)
        if face.getname()[0] == wanted:
            return face
    raise SystemExit(f"{wanted} is not in {CJK}")


def lines(text: str, face) -> list[str]:
    """The most even split into two lines; a line break in the caption wins."""
    if "\n" in text:
        return text.split("\n")
    words = text.split(" ")
    if len(words) < 3:
        return [text]
    splits = [(" ".join(words[:i]), " ".join(words[i:])) for i in range(1, len(words))]
    return list(min(splits, key=lambda pair: max(face.getlength(pair[0]), face.getlength(pair[1]))))


def caption_size(language: str, family: str, width: int) -> int:
    """One size for the whole set, so the pictures match when seen side by side."""
    size = int(width * LAYOUT[family][3])
    while size > 40:
        face = font(language, size)
        if all(face.getlength(line) <= width * 0.88
               for key in ORDER for line in lines(CAPTIONS[language][key], face)):
            return size
        size -= 2
    raise SystemExit(f"{language}: a caption is too long")


def compose(screen: Image.Image, text: str, language: str, family: str, size: int) -> Image.Image:
    width, height = screen.size
    band, share, radius, _ = LAYOUT[family]
    picture = Image.new("RGB", (1, height))
    for y in range(height):
        t = y / (height - 1)
        picture.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    picture = picture.resize((width, height))
    draw = ImageDraw.Draw(picture)
    face = font(language, size)
    rows = lines(text, face)
    leading = round(size * 1.16)
    y = round(height * band / 2 - leading * (len(rows) - 1) / 2 + size * 0.12)
    for row in rows:
        draw.text((width / 2, y), row, font=face, fill="white", anchor="mm")
        y += leading

    inner = round(width * share)
    tall = round(inner * height / width)
    corner, frame = round(width * radius), max(6, round(width * 0.009))
    left, top = (width - inner) // 2, round(height * band)
    scale = 3
    mask = Image.new("L", ((inner + 2 * frame) * scale, (tall + 2 * frame) * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1),
                                           (corner + frame) * scale, fill=255)
    picture.paste((12, 12, 12), (left - frame, top - frame),
                  mask.resize((inner + 2 * frame, tall + 2 * frame), Image.LANCZOS))
    mask = Image.new("L", (inner * scale, tall * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), corner * scale, fill=255)
    picture.paste(screen.resize((inner, tall), Image.LANCZOS), (left, top),
                  mask.resize((inner, tall), Image.LANCZOS))
    return picture


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--language", default="all", choices=["all", *LANGUAGES])
    parser.add_argument("--family", default="all", choices=["all", *LAYOUT])
    parser.add_argument("--output", type=Path, default=ROOT / "docs/app-store/screenshots")
    args = parser.parse_args()
    for language in LANGUAGES if args.language == "all" else [args.language]:
        for family in LAYOUT if args.family == "all" else [args.family]:
            source = next(iter(args.input.rglob(f"cadence-{family}-{language}-screenshots/light")), None)
            if source is None:
                raise SystemExit(f"no {family} pictures for {language} in {args.input}")
            base = args.output if language == "en" else args.output / language.lower()
            target = base / family / "store"
            target.mkdir(parents=True, exist_ok=True)
            size = None
            for number, key in enumerate(ORDER, 1):
                with Image.open(source / f"{family}-store-{key}.png") as image:
                    screen = image.convert("RGB")
                size = size or caption_size(language, family, screen.width)
                compose(screen, CAPTIONS[language][key], language, family, size).save(
                    target / f"{number:02d}-{key}.png")
            print(f"{language} {family}: {len(ORDER)} pictures, caption {size} px")


if __name__ == "__main__":
    main()
