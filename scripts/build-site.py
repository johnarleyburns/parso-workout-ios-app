#!/usr/bin/env python3
"""Build the website in every language of languages.json.

docs/index.html, docs/privacy.html and docs/terms.html are the only pages edited
by hand. Every other language is generated from them with the translations in
marketing/site-i18n/<language>.json, so no page can fall behind.

    python3 scripts/build-site.py            write all pages
    python3 scripts/build-site.py --check    fail when a page or text is missing
    python3 scripts/build-site.py --missing es   print untranslated text

Text between <!-- en-only --> and <!-- /en-only --> stays on the English page.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
BASE = "https://johnarleyburns.github.io/parso-workout-ios-app/"
PAGES = ["index.html", "privacy.html", "terms.html"]
LANGUAGES = json.loads((ROOT / "languages.json").read_text())["languages"]

EN_ONLY = re.compile(r"[ \t]*<!-- en-only -->.*?<!-- /en-only -->\n?", re.S)
TOKEN = re.compile(r"<(style|script)\b.*?</\1>|<!--.*?-->|<[^>]+>|[^<]+", re.S)
ATTRIBUTE = re.compile(r'(\s(?:alt|aria-label|title)=")([^"]+)(")')
CONTENT = re.compile(r'(\scontent=")([^"]+)(")')
DESCRIBES = re.compile(r'name="description"|property="og:(?:title|description)"')
WORDS = re.compile(r"[^\W_]")  # numbers too: 1,000 is 1.000 in German
# At either end of a translation: no space there (Garmin-<code>.fit</code>-Datei).
JOIN = "\u2060"


def prefix(language):
    return "../" if language["site"] else ""


def folder(language):
    return language["site"] + "/" if language["site"] else ""


def link(source, target):
    """The path from one language's home page to another's."""
    return "./" if source is target else (prefix(source) + folder(target) or "./")


def replace_block(html, name, body):
    pattern = re.compile(rf"(<!-- {name} -->).*?(<!-- /{name} -->)", re.S)
    return pattern.sub(lambda m: m.group(1) + body + m.group(2), html)


def language_blocks(html, language, page):
    """Links between the languages, on every page that has the markers."""
    alternates = "".join(
        f'\n<link rel="alternate" hreflang="{l["app"]}" href="{BASE}{folder(l)}{"" if page == "index.html" else page}">'
        for l in LANGUAGES)
    html = replace_block(html, "alternates", alternates + "\n")
    options = "".join(
        f'\n      <option value="{link(language, l)}"{" selected" if l is language else ""}>{l["name"]}</option>'
        for l in LANGUAGES)
    html = replace_block(html, "language-options", options + "\n      ")
    footer = "".join(
        f'<a href="{link(language, l)}" hreflang="{l["app"]}" lang="{l["app"]}">{l["name"]}</a>' for l in LANGUAGES)
    return replace_block(html, "language-links", footer)


def texts(html):
    """Every piece of text a reader or a screen reader can meet."""
    found = []
    translate(html, lambda text: found.append(text) or text)
    return list(dict.fromkeys(found))


def translate(html, lookup):
    def value(match):
        text = match.group(2)
        return match.group(1) + (lookup(text) if WORDS.search(text) else text) + match.group(3)

    skipping = False
    out = []
    for match in TOKEN.finditer(html):
        token = match.group(0)
        if token.startswith(("<style", "<script")):
            out.append(token)
        elif token.startswith("<!--"):
            if token in ("<!-- language-options -->", "<!-- language-links -->"):
                skipping = True
            elif token in ("<!-- /language-options -->", "<!-- /language-links -->"):
                skipping = False
            out.append(token)
        elif token.startswith("<"):
            if not skipping:
                token = ATTRIBUTE.sub(value, token)
                if DESCRIBES.search(token):
                    token = CONTENT.sub(value, token)
            out.append(token)
        elif skipping or not WORDS.search(token):
            out.append(token)
        else:
            text = " ".join(token.split())
            lead = token[:len(token) - len(token.lstrip())]
            tail = token[len(token.rstrip()):]
            text = lookup(text)
            lead = "" if text.startswith(JOIN) else lead
            tail = "" if text.endswith(JOIN) else tail
            out.append(lead + text.strip(JOIN) + tail)
    return "".join(out)


def localized_asset(language, path):
    own = f"assets/{language['site']}/{path}"
    return f"../{own}" if (DOCS / own).is_file() else f"../assets/{path}"


def build(page, language, strings, missing):
    html = (DOCS / page).read_text()
    if not language["site"]:
        return language_blocks(html, language, page)
    html = EN_ONLY.sub("", html)
    html = language_blocks(html, language, page)

    def lookup(text):
        if text in strings:
            return strings[text]
        missing.append(text)
        return text

    html = translate(html, lookup)
    html = html.replace('<html lang="en"', f'<html lang="{language["app"]}"', 1)
    html = re.sub(r'(?<=["(])assets/([^")]+)', lambda m: localized_asset(language, m.group(1)), html)
    for tag in ('<link rel="canonical" href="', '<meta property="og:url" content="'):
        html = html.replace(tag + BASE, tag + BASE + folder(language))
    return html


def catalog(language):
    path = ROOT / "marketing" / "site-i18n" / f"{language['app']}.json"
    return json.loads(path.read_text()) if path.is_file() else {}


def source_texts():
    found = []
    for page in PAGES:
        found += texts(EN_ONLY.sub("", (DOCS / page).read_text()))
    return list(dict.fromkeys(found))


def problems():
    """What keeps the website from being complete in every language."""
    errors = []
    source = source_texts()
    for language in LANGUAGES:
        strings = catalog(language)
        if language["site"]:
            for text in source:
                if not str(strings.get(text, "")).strip():
                    errors.append(f"website: {language['app']} has no translation for {text[:70]!r}")
            for text in set(strings) - set(source):
                errors.append(f"website: {language['app']} translates text that is gone: {text[:70]!r}")
        for page in PAGES:
            path = DOCS / folder(language) / page
            if not path.is_file():
                errors.append(f"website: {path.relative_to(ROOT)} is missing")
            elif path.read_text() != build(page, language, strings, []):
                errors.append(f"website: {path.relative_to(ROOT)} is out of date; run scripts/build-site.py")
    known = {l["site"] for l in LANGUAGES}
    for path in DOCS.glob("*/index.html"):
        if path.parent.name not in known:
            errors.append(f"website: {path.relative_to(ROOT)} is not in languages.json")
    return errors


def main():
    if "--missing" in sys.argv:
        code = sys.argv[sys.argv.index("--missing") + 1]
        strings = next(catalog(l) for l in LANGUAGES if l["app"] == code)
        print(json.dumps([t for t in source_texts() if t not in strings], ensure_ascii=False, indent=2))
        return 0
    if "--check" in sys.argv:
        errors = problems()
        for error in errors[:100]:
            print(f"  - {error}")
        return 1 if errors else 0
    for language in LANGUAGES:
        missing = []
        strings = catalog(language)
        for page in PAGES:
            path = DOCS / folder(language) / page
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(build(page, language, strings, missing))
        note = f", {len(set(missing))} texts missing" if missing else ""
        print(f"{language['app']}: {len(PAGES)} pages{note}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
