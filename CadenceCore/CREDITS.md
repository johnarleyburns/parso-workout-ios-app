# Credits — package-backed data

## free-exercise-db++
- Source: https://github.com/johnarleyburns/free-exercise-db-plusplus
- Pinned release: **v1.22.0** (`21c25f3f8ada85e56da68a663027c8dbf220dc61`)
- Swift package dependency: `FreeExerciseDBPlusPlus` **1.22.0**; schema `0.4.0`,
  converter `0.9.1`, 938 exercises. DB++ bundles the offline database and its
  license; CadenceCore does not duplicate that resource.
- License: **Unlicense** (public domain) — see
  No attribution or share-alike is required; this credit is open-source hygiene,
  not an obligation.
- What it is: an evidence-audited annotation layer over `yuhonas/free-exercise-db`.
  Every upstream record is preserved **verbatim** under each entry's `source`
  field — we verified the two are byte-identical for all 938 records and every
  field before adopting it — and DB++ adds:
  - a normalized 20-muscle ontology, which
    `MuscleGroup` mirrors exactly;
  - `direct` / `indirect` / `stabilizers` muscle roles per movement, with the
    published set-credit convention 1.0 / 0.5 / 0.0;
  - `volumeEligible`, which excludes stretching, plyometrics and cardio from
    weekly volume;
  - movement classification (`trainingTypes`, `modalities`, `sportContexts`,
    `competitionMovements`) and canonical movement `patterns`;
  - canonical `requiredSetup` equipment IDs and localized equipment labels;
  - localized exercise instructions for all 14 non-English DB++ locales, with
    explicit machine-translation provenance and review status;
  - 78 literature references with PMIDs/DOIs and 93 pattern-level evidence
    summaries, which is how every muscle attribution the app shows can cite the
    work it came from.
- It is decoded by DB++ and transformed into our taxonomy by
  `ImportedExerciseLibrary` through `TrainingEngineBridge`.

### DB++ catalog-addition imagery

Free Exercise DB++ v1.22.0 supplies two reviewed images for every one of its
938 exercises (`source.images`: `<exerciseId>/0.jpg` and `<exerciseId>/1.jpg`);
1,876 paths total. The 873 upstream records keep the upstream image paths and
licenses. The 65 DB++ catalog additions ship their images under `exercises/` in
the DB++ repository:

- 62 image sets are **CC0 1.0 Universal** (56 Open Exercise Illustrations
  AI-generated start/end illustrations plus 6 frames extracted from CC0
  Workout Free Videos).
- 3 image sets are **CC BY-SA 4.0**: `Machine_Chest-Supported_Row`,
  `Assisted_Chin-Up`, and `Resisted_Neck_Rotation_Isometric` (Bryl Lim /
  Workout Guide and wger.de); attribution, license links, change notes, and
  share-alike obligations apply.
- Per-exercise source URLs, credits, modifications, match notes, and AI-content
  warnings are retained in `CadenceCore/IMAGE-CREDITS.md`, copied from DB++
  v1.22.0 `docs/IMAGE-CREDITS.md`.

Only the first 873 records have public-domain upstream imagery from
`yuhonas/free-exercise-db`; the other 65 are bundled from the reviewed DB++
v1.22.0 additions so the app has zero image gaps.

## free-exercise-db
- Source: https://github.com/yuhonas/free-exercise-db
- Pinned commit: `b0eed061e1c832b3ed815fbaa4b45b3cdc14df49`
- License: **Unlicense** (public domain).
- Reached through DB++'s `source` field: exercise names, instructions, muscles,
  equipment, level, and the public-domain demonstration images.
- Images are **bundled**, not fetched at runtime (NFR-3):
  `scripts/build-exercise-images.sh` downloads the 873 upstream image sets from
  the pinned upstream commit and the 65 DB++ addition image sets from the pinned
  DB++ release, downscales to HEIC (≤400px, quality 70), and writes all 1,876
  files to `Sources/CadenceExerciseImages/Resources/ExerciseImages/<id>/{0,1}.heic`
  (~36 MB, committed). `ExerciseImageCatalog` resolves them from `Bundle.module`;
  the Watch app carries a separate downscaled catalog (`240px`, quality 55) with
  all 1,876 flattened `ExerciseImages/<id>_{0,1}.heic` files.
  `scripts/check-no-network.sh` keeps the runtime network-free.
