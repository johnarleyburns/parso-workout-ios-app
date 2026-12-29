#!/usr/bin/env python3
"""Every text in the code has a translation, and the translations use gym words.

1. A text in the Swift code that is missing from its String Catalog shows English
   in every language, without any warning from Xcode.
2. Words that only a translation without context produces (a lift as an elevator,
   a store as a shop, "On" as a preposition) may not come back.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PHONE, WATCH = "Cadence/Cadence/", "Cadence/Cadence Watch App Watch App/"
FEATURES, CORE = "CadenceCore/Sources/CadenceFeatures/Resources/", "CadenceCore/Sources/CadenceCore/Resources/"
CATALOGS = {name: json.loads((ROOT / name / "Localizable.xcstrings").read_text())["strings"]
            for name in (PHONE, WATCH, FEATURES, CORE)}

LOCALIZED = r"String\(\s*localized:\s*"
VIEWS = "|".join([
    r"(?<![\w.])Text\(\s*", r"LocalizedStringKey\(\s*", r"LocalizedStringResource\(\s*", r"Announcement\(\s*",
    *(rf"\b{v}\(\s*" for v in ("Label", "Button", "Section", "Toggle", "Picker", "TextField", "LabeledContent", "Menu", "Link")),
    *(rf"\.{m}\(\s*" for m in ("navigationTitle", "accessibilityLabel", "accessibilityHint", "accessibilityValue",
                               "alert", "confirmationDialog", "watchScreenTitle"))])
ARGUMENTS = r"(?<![\w.])(?:title|subtitle|detail|label|text|message|failureMessage):\s*(?=\"[A-Z])"
UNTRANSLATED = {"WatchConnectivity"}
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:@|lld|ld|d|\.\d+f|f|lf)")
VALUE = "\x01"

# Language -> words that are wrong wherever they appear.
WRONG = {
    "de": [r"\bAufzug", r"\bIhnen\b"],
    "es": [r"\busted", r"ascensor", r"\btiendas?\b", r"Apple Health"],
    "fr": [r"ascenseur", r"\bmagasin", r"représentants", r"\b([Tt]u|[Tt]on|[Tt]es|[Tt]oi)\b", r"Apple Health"],
    "nl": [r"\b[Uu]w\b", r"\bwinkels?\b", r"\bnotulen\b", r"Apple Health"],
    "pt-BR": [r"elevador", r"\blojas?\b", r"\batas\b", r"Apple Health"],
    "zh-Hans": ["您", "电梯", "商店", "合作伙伴", "Apple Health"],
    "zh-Hant": ["您", "電梯", "商店", "合作夥伴", "Apple Health"],
}
# Short labels that were wrong before, the same on phone and Watch.
LABELS = {
    "On": ["Ein", "Sí", "Activé", "Aan", "Ativado", "开", "開"],
    "Off": ["Aus", "No", "Désactivé", "Uit", "Desativado", "关", "關"],
    "End": ["Beenden", "Terminar", "Terminer", "Beëindig", "Encerrar", "结束", "結束"],
    "Find": ["Suchen", "Buscar", "Rechercher", "Zoeken", "Buscar", "查找", "尋找"],
}


def literal(text, at):
    """The string literal at text[at] == '"', each interpolation as VALUE, and where it ends."""
    out, at = "", at + 1
    while text[at] != '"':
        if text[at] == "\n":
            return None, at
        if text[at] != "\\":
            out, at = out + text[at], at + 1
        elif text[at + 1] == "(":
            depth, at = 1, at + 2
            while depth:
                if text[at] == '"':
                    _, at = literal(text, at)
                    continue
                depth += {"(": 1, ")": -1}.get(text[at], 0)
                at += 1
            out += VALUE
        elif text[at + 1] == "u":
            end = text.index("}", at)
            out, at = out + chr(int(text[at + 3:end], 16)), end + 1
        else:
            out, at = out + {"n": "\n", "t": "\t"}.get(text[at + 1], text[at + 1]), at + 2
    return out, at + 1


def shape(key):
    return PLACEHOLDER.sub(VALUE, key).replace("%%", "%")


def untranslated(files, keys):
    """(place, text) of every text in the code that its catalog does not have."""
    for name, source in files:
        source = re.sub(r"(?m)^\s*//.*$", lambda m: " " * len(m.group()), source)
        package = name.startswith("CadenceCore/")
        for match in re.finditer(rf'({LOCALIZED if package else "|".join((LOCALIZED, VIEWS, ARGUMENTS))})(?="(?!""))', source):
            text, end = literal(source, match.end())
            if not text or text in UNTRANSLATED or not re.search(r"[A-Za-z]{2}", text.replace(VALUE, "")):
                continue
            if name.startswith(WATCH):
                home = WATCH
            elif name.startswith("CadenceCore/Sources/CadenceCore/"):
                home = CORE
            else:
                home = FEATURES if package else PHONE
            if re.match(r"[^\"]{0,80}?bundle: FeatureLocalization\.bundle", source[end:end + 120], re.S):
                home = FEATURES
            if shape(text) not in keys[home]:
                yield f"{name}:{source.count(chr(10), 0, match.start()) + 1}", text.replace(VALUE, "%@")


def values(node):
    if isinstance(node, dict):
        if "value" in node and isinstance(node["value"], str):
            yield node["value"]
        for child in node.values():
            yield from values(child)


def wording(catalogs):
    languages = list(WRONG)
    for path, strings in catalogs.items():
        for key, entry in strings.items():
            for code, words in WRONG.items():
                for text in values(entry.get("localizations", {}).get(code, {})):
                    for word in words:
                        if re.search(word, text):
                            yield f"{path} {code} {key[:60]!r} has a wrong word: {text[:100]!r}"
            for code, wanted in zip(languages, LABELS.get(key, [])):
                found = list(values(entry.get("localizations", {}).get(code, {})))
                if found != [wanted]:
                    yield f"{path} {code} {key!r} is {found}, not {wanted!r}"


def self_test():
    keys = {home: {"Known", f"{VALUE} saved"} for home in CATALOGS}
    code = 'Text("Known"); Text("\\(name ?? String(localized: "Known")) saved"); Text("New")\n// Text("Comment")'
    assert [t for _, t in untranslated([(PHONE + "A.swift", code)], keys)] == ["New"]
    bad = {"x": {"On": {"localizations": {"es": {"stringUnit": {"value": "En"}}}}}}
    assert any("not 'Sí'" in e for e in wording(bad))


def main():
    self_test()
    files = [(str(p.relative_to(ROOT)), p.read_text()) for folder in (PHONE, WATCH, "CadenceCore/Sources")
             for p in sorted((ROOT / folder).glob("**/*.swift")) if "Screenshot" not in p.name]
    keys = {name: {shape(k) for k in strings} for name, strings in CATALOGS.items()}
    errors = [f"{place} is not in the String Catalog: {text[:100]!r}" for place, text in untranslated(files, keys)]
    errors += wording(CATALOGS)
    if errors:
        print("app text guardrail failed:")
        print("\n".join(f"  - {e}" for e in errors[:120]))
        return 1
    print("app text guardrail: every text in the code has a translation")
    return 0


if __name__ == "__main__":
    sys.exit(main())
