# Vendored Free Yoga DB++ Swift loader

- Upstream: https://github.com/johnarleyburns/free-yoga-db-plusplus
- Release: `v0.1.0-preview`
- Release commit: `f1426eb`
- Vendored on: 2026-12-11
- Purpose: read the pinned `free-yoga-db-plusplus.json` catalog without a
  remote SwiftPM resolution (the upstream `Package.swift` lives under
  `packages/swift/FreeYogaDBPlusPlus`, not at the repository root).

The vendored files are the MIT-licensed Swift loader only. The bundled database
and photos are separate artifacts:

- Database and routine/pose records: CC BY-SA 4.0.
- Original Cladiron/fydb++ annotations: CC BY 4.0.
- Each photo: the license recorded in its media record (`license`,
  `licenseUrl`, `filePageUrl`, `attributionText`). Most are CC BY-SA 4.0
  Wikimedia Commons files; see the catalog JSON for the exact per-file terms.
- The media records mark `modelReleaseStatus: unknown`, so none of the photos
  may be used in marketing material.

The database is bundled at
`CadenceCore/Sources/CadenceCore/Resources/free-yoga-db-plusplus.json`,
without `translations.catalogs` and `translations.instructionCatalogs` (exact
copies of each pose's `localizedNames` and `localizedInstructions`) and without
whitespace, to keep the Watch app under Apple's 75 MB limit. Do the same when
updating it; a test and `scripts/check-watch-size.py` check this. The
reviewed 800 px thumbnails are bundled at
`CadenceCore/Sources/CadenceYogaMedia/Resources/YogaMedia/thumbs/`.
