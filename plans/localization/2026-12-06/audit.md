# Localization audit — 2026-12-06

Scope: every shipped String Catalog and every localizable Swift source string in
the iOS app, embedded Watch app, widgets, `CadenceCore`, `CadenceFeatures`,
`CadenceWorkoutFeatures`, and `CadencePhoneFeatures`.

## Supported locales

`en`, `en-GB`, `de`, `es`, `fr`, `nl`, `pt-BR`, `zh-Hans`, `zh-Hant` (plus the
`Base` development region).

## Result

- **10 catalogs, 3,879 keys, 9 locales** — every key has a non-empty value in
  every supported locale.
- Compiler extraction added **1,112 previously uncatalogued keys**:
  - app: 600
  - Watch app: 164
  - `CadenceCore`: 257
  - `CadenceFeatures` (shared runtime): 88
  - widgets: 1
  - Watch widgets: 2
- Keys that were present but missing some locales were filled (`Strength this
  week`, `Contribute to Development`, support/purchase copy, draft copy, etc.).
- Hand-built English plural in `ExerciseSelectionPolicy.countText` replaced with
  catalog lookups (`1 exercise` / `%lld exercises`).
- No localizable simple string literal remains outside the catalogs after
  unescaping the source literals.
- Every translated value preserves the source key's `%@` / `%lld` / `%%`
  placeholders (positional forms normalised before comparison).
- Ambiguous machine terms were corrected for the domain (`set` → serie/série,
  `HR` → heart rate rather than human resources, Chinese workout/exercise terms).

## Translation status

New/filled values are marked `needs_review`, matching the repository's catalog
workflow: the app never falls back to English, but a native speaker should still
review tone and domain terminology in each locale. `en-GB` uses British spelling.

## Guardrail

`scripts/check-localization-coverage.sh` now runs in:

- `make guardrails`
- `scripts/ci-validate.sh`
- the iOS workflow's guardrail step

It fails on a missing locale, an empty value, an unexpected state, a stale key,
a non-plural translation of an English plural, or a hand-built English plural.

Re-run locally:

```bash
bash scripts/check-localization-coverage.sh
```
