#!/usr/bin/env python3
"""English text that would never be translated.

SwiftUI translates a literal only where a LocalizedStringKey is expected. Hand it to
one of our own views or functions that takes a String and it stays English in every
language, with nothing in the String Catalogs to show for it. This finds those
literals; wrap them in String(localized:).
"""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
# Not text for a person.
SKIP_LABELS = re.compile(r"(?i)(identifier|identifiers|^id$|id$|ids$|idprefix|prefix|^key$|key$|symbol|systemimage|systemname|image|icon|glyph|"
                         r"^path$|url|^name$|filename|rawvalue|format|route|^kind$|domain|category|storedid|suitename|screen|appearance|separator|terminator|sku|version|source|^by$|scenario|reason|rawtype|^type$|^ext$|^named$|status|command|action$|operation|event)")
SKIP_FILES = re.compile(r"(Screenshot|Preview Content|/Debug|PreviewData)")
TYPES = {"String", "String?"}


def files():
    for base in ("Cadence/Cadence", "Cadence/Cadence Watch App Watch App", "CadenceWidgets", "CadenceWatchWidgets"):
        for p in sorted((ROOT / base).rglob("*.swift")):
            if not SKIP_FILES.search(str(p)):
                yield p


def strip(text):
    """Blank comments and #if DEBUG previews without moving anything."""
    blank = lambda m: re.sub(r"[^\n]", " ", m.group(0))
    text = re.sub(r"^[ \t]*///?[^\n]*", blank, text, flags=re.M)
    return re.sub(r"#Preview.*", blank, text, flags=re.S)


def closing(text, i):
    """Index of the parenthesis closing the one at i; string literals are skipped."""
    depth = 0
    while i < len(text):
        c = text[i]
        if c == '"':
            i = string_end(text, i)
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return len(text)


def string_end(text, i):
    if text.startswith('"""', i):
        j = text.find('"""', i + 3)
        return len(text) if j < 0 else j + 3
    i += 1
    while i < len(text) and text[i] != '"':
        if text[i] == "\\":
            if text[i + 1] == "(":
                i = closing(text, i + 1) + 1
                continue
            i += 1
        i += 1
    return i + 1


def split_args(text):
    out, start, i = [], 0, 0
    while i < len(text):
        c = text[i]
        if c == '"':
            i = string_end(text, i)
            continue
        if c in "([{":
            i = closing(text, i) + 1
            continue
        if c == ",":
            out.append((start, text[start:i]))
            start = i + 1
        i += 1
    out.append((start, text[start:]))
    return out


def params(body):
    """(key, name, type) for each parameter; unlabelled ones are keyed by position."""
    position = 0
    for _, arg in split_args(body):
        a = re.match(r"\s*(?:@\w+\s+)*(\w+)(?:\s+(\w+))?\s*:\s*([\w.?]+)", arg)
        if not a:
            continue
        if a[1] == "_":
            yield f"_{position}", a[2] or "", a[3]
            position += 1
        else:
            yield a[1], a[1], a[3]


def declarations(text):
    """name -> {parameter: {(name, type)}} for the functions and views in one file"""
    decls = {}
    def add(name, key, inner, type_):
        decls.setdefault(name, {}).setdefault(key, set()).add((inner, type_))
    for m in re.finditer(r"([^\n]*)\bfunc\s+(\w+)\s*(?:<[^>(]*>)?\s*\(", text):
        if "@_disfavoredOverload" in m[1]:
            continue
        for key, inner, type_ in params(text[m.end():closing(text, m.end() - 1)]):
            add(m[2], key, inner, type_)
    for m in re.finditer(r"\bstruct\s+(\w+)[^{]*\{", text):
        body = text[m.end():closing(text, m.end() - 1)]
        depth = 0
        for line in body.split("\n"):
            v = re.match(r"\s*(?:let|var)\s+(\w+)\s*:\s*([\w.?]+)\s*(?:=.*)?$", line) if depth == 0 else None
            if v:
                add(m[1], v[1], v[1], v[2])
            depth += line.count("{") - line.count("}")
        for i in re.finditer(r"\binit\s*\(", body):
            for key, inner, type_ in params(body[i.end():closing(body, i.end() - 1)]):
                add(m[1], key, inner, type_)
    return decls


def literals(expr):
    """String literals the argument itself can evaluate to (a ? b : c, a ?? b)."""
    i = 0
    while i < len(expr):
        c = expr[i]
        if c == '"':
            j = string_end(expr, i)
            before = expr[:i].rstrip()
            if before == "" or before[-1] in "?:":
                yield i, expr[i:j]
            i = j
        elif c in "([{":
            i = closing(expr, i) + 1
        else:
            i += 1


def words(literal):
    text = literal
    while "\\(" in text:
        i = text.index("\\(")
        text = text[:i] + text[closing(text, i + 1) + 1:]
    return re.search(r"[A-Za-z]{2}", text)


def main():
    sources = {p: strip(p.read_text()) for p in files()}
    per_file = {p: declarations(t) for p, t in sources.items()}
    everywhere = {}
    for decls in per_file.values():
        for name, keys in decls.items():
            for key, types in keys.items():
                everywhere.setdefault(name, {}).setdefault(key, set()).update(types)
    found = []
    for path, text in sources.items():
        for m in re.finditer(r"(?<!func )\b(\w+)\s*\(", text):
            # A private helper of the same name in this file is the one being called.
            keys = per_file[path].get(m[1]) or everywhere.get(m[1])
            if not keys:
                continue
            position = 0
            for offset, arg in split_args(text[m.end():closing(text, m.end() - 1)]):
                a = re.match(r"\s*(\w+)\s*:(?!:)", arg)
                key, value = (a[1], arg[a.end():]) if a else (f"_{position}", arg)
                position += 0 if a else 1
                known = keys.get(key)
                if not known or not {t for _, t in known} <= TYPES or any(SKIP_LABELS.search(n) for n, _ in known):
                    continue
                for start, lit in literals(value):
                    if words(lit) and lit not in ALLOWED:
                        at = m.end() + offset + (a.end() if a else 0) + start
                        found.append((path.relative_to(ROOT), text.count("\n", 0, at) + 1, m[1], key, lit, at))
    if "--positions" in sys.argv:
        return found
    # The packages' own helpers look their key up in one catalog each.
    missing = []
    for helper, catalog in (("coreText", "CadenceCore"), ("featureText", "CadenceFeatures")):
        path = ROOT / f"CadenceCore/Sources/{catalog}/Resources/Localizable.xcstrings"
        known = json.loads(path.read_text())["strings"]
        for p in sorted((ROOT / "CadenceCore/Sources").rglob("*.swift")):
            for m in re.finditer(helper + r'\("((?:[^"\\]|\\.)*)"\)', strip(p.read_text())):
                key = re.sub(r"\\\(.*?\)+(?=\W|$)", "%@", m[1])
                if key not in known and "\\(" not in m[1]:
                    missing.append(f"{p.relative_to(ROOT)}: {helper}({key!r}) is not in {path.relative_to(ROOT)}")
    for line in missing:
        print(line)
    if missing:
        return 1
    for path, line, call, label, lit, _ in found:
        print(f"{path}:{line}: {call}({label}: {lit}) is never translated; use String(localized:)")
    if found:
        print(f"literal localization guardrail: {len(found)} untranslatable literals")
        return 1
    print("literal localization guardrail: OK")
    return 0


# The same in every language.
ALLOWED = {'"VO\\u{2082}max"', '"GPS"', '"RPE"', '"RIR"', '"Cladiron"', '"Tabata"', '"BPM"', '"WatchConnectivity"',
           # Log labels.
           '"status"', '"sample"'}

if __name__ == "__main__":
    sys.exit(main())
