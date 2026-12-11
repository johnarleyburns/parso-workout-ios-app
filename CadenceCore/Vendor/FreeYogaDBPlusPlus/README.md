# FreeYogaDBPlusPlus — Swift package

Foundation-only Swift loader, search, routine expansion, and validation for
[Free Yoga DB++](../../../README.md).

**License split:** this package is MIT code. It does **not** embed the database.
The database is a separate CC BY-SA 4.0 data artifact. Cladiron should bundle a
pinned release as the `FreeYogaDBPlusPlusData` resource package; fydb++ release
tooling will generate that artifact from `generated/`.

- iOS 15+, macOS 12+, watchOS 8+
- Swift 6 tools, Swift 5 language mode
- Foundation only: no Python, subprocess, network, UIKit, or SwiftUI dependency
- No network access and no mutation of source documents
- Android/Kotlin and web packages are separate

## Build and test

```sh
swift test
```

From the repository root:

```sh
make test
```

If the Swift toolchain is not installed, the root `make test` skips this target
with a message.

## Load

```swift
import FreeYogaDBPlusPlus

let url = URL(fileURLWithPath: "free-yoga-db-plusplus.json")
let db = try Database.load(from: url)

// Or from Data:
let db = try Database.load(data: data)
```

The loader keeps each record as `[String: Any]` and exposes typed wrappers, so
callers can read extra fields without waiting for a model update.

## Lookup and localized text

```swift
let pose = try db.pose("warrior-ii")
print(pose.preferredName(locale: "es"))   // es -> base -> en fallback
print(pose.description(locale: "ja"))
print(pose.directMuscles)
print(pose.safetyFlags)

let routine = try db.routine("sunrise-salute")
print(routine.minutes, routine.totalSec, routine.durationMatches)
```

Pose and routine IDs are the stable identity. Localized names never replace
them. Fallback is per field: a missing localized description or cue falls back
to English without discarding other translated fields.

## Search and filters

```swift
db.searchPoses("warrior")
db.searchPoses(muscle: "hamstrings")
db.searchPoses(pattern: "forward_fold")
db.searchRoutines("sleep")
db.routinesForIntent("mobility")
db.posesForMuscle("glutes")
db.posesForPattern("twist")
```

Search folds case and diacritics. It matches IDs, English names, Sanskrit,
localized preferred names, aliases, alternate names, categories, intents, and
localized routine titles/summaries.

## Flows and routine expansion

```swift
let routine = try db.routine("ashtanga-primary")
let timeline = try routine.expand(in: db)
print(timeline.count, timeline.reduce(0) { $0 + $1.holdSec })
```

Expansion resolves every pose and flow, expands rounds, and returns
`ExpandedStep` records. A routine's flow-block `holdSec` is authoritative. If it
differs from the flow's `estimatedSec`, flow holds are distributed
proportionally so the routine total stays exact; those steps have
`scaled == true`.

This matters for the full Ashtanga Primary Series, whose Surya A/B blocks are
paced longer than the shared base flows.

## Evidence and media

```swift
let reference = try db.evidence("mustian2013YogasSleep")
for (mediaId, entry) in db.media {
    print(mediaId, entry)
}
```

Evidence is routine-level. Pose muscle annotations are descriptive and carry
their own confidence/review status; they are not EMG claims.

## Validation

```swift
let errors = db.validate()
precondition(errors.isEmpty, errors.joined(separator: "\n"))
```

Validation checks counts, IDs, licenses, source references, classification
values, muscle ontology, safety flags, flow references, routine references,
durations, evidence IDs, and media licenses.

For the normative JSON Schema, use the Python reference CLI or any JSON Schema
validator with `schemas/free-yoga-db-plusplus.schema.json`.

## Verification status

The package builds and its 13 unit tests pass with Swift 6.4.3 on Linux. Apple
platform builds still need to run in Xcode CI before the Cladiron integration
PR.

## Related

- [Database preview](../../../docs/GENERATED-DATABASE.md)
- [Schema](../../../docs/SCHEMA.md)
- [Multilingual policy](../../../docs/MULTILINGUAL.md)
- [Language support plan](../../../docs/LANGUAGE-SUPPORT.md)
- [Cladiron integration plan](https://github.com/johnarleyburns/parso-workout-intervals)
