#!/usr/bin/env python3
"""Writes CadenceCore/Sources/CadenceCore/Resources/ExerciseNames/<locale>.json.

The exercise database is 19 MB. Decoding it just to show a name froze the Watch
for seconds, so each language's names are kept in a small file of their own.
Run this after updating the free-exercise-db-plusplus package:

    python3 scripts/build-exercise-names.py path/to/free-exercise-db-plusplus.json

ExerciseNameTableTests fails when these files no longer match the package.
"""
import json
import pathlib
import sys

OUT = pathlib.Path(__file__).resolve().parent.parent / "CadenceCore/Sources/CadenceCore/Resources/ExerciseNames"


def key(name):
    return " ".join(name.lower().split())


def main(source):
    exercises = json.loads(pathlib.Path(source).read_text(encoding="utf-8"))["exercises"]
    if isinstance(exercises, dict):
        exercises = list(exercises.values())
    tables = {}
    for exercise in sorted(exercises, key=lambda e: e["exerciseId"]):
        canonical = exercise["source"].get("name")
        if not isinstance(canonical, str):
            continue
        names = exercise.get("localizedNames") or {}
        english = names.get("en") or {}
        keys = {canonical, english.get("preferred", canonical), *english.get("aliases", [])}
        for locale, translation in names.items():
            table = tables.setdefault(locale, {})
            for name in keys:
                table.setdefault(key(name), translation["preferred"])
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.json"):
        old.unlink()
    for locale, table in sorted(tables.items()):
        text = json.dumps(table, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        (OUT / f"{locale}.json").write_text(text + "\n", encoding="utf-8")
        print(locale, len(table))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
