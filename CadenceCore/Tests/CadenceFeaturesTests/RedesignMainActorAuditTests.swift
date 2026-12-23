import Foundation
import Testing

/// Source-level guards for the 2026-12-21 redesign MainActor/scroll audit.
/// The Linux agent has no physical-device Instruments trace; these lock the
/// dataflow properties that removed synchronous image decoding, per-body JSON
/// and plan expansion, main-actor HealthKit sample aggregation, and
/// whole-screen timer invalidation from scrolling surfaces.
struct RedesignMainActorAuditTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func chunk(_ text: String, from startMarker: String, to endMarker: String) throws -> String {
        let start = try #require(text.range(of: startMarker), "missing \(startMarker)")
        let tail = text[start.lowerBound...]
        let end = try #require(tail.range(of: endMarker), "missing \(endMarker)")
        return String(tail[..<end.lowerBound])
    }

    @Test func yogaPhotosDecodeOffMainWithBoundedCache() throws {
        let view = try source("Cadence/Cadence/Features/Yoga/YogaPhotoView.swift")
        #expect(!view.contains("UIImage(data:"), "yoga photos must not decode JPEG data in the view")
        #expect(!view.contains("UIImage(contentsOfFile:"), "yoga photos must not read files in the view")
        #expect(view.contains("YogaImagePipeline.shared.image(for: request)"))
        #expect(view.contains("Image(decorative: image"))
        #expect(view.contains(".task(id: request?.cacheKey)"))

        let pipeline = try source("Cadence/Cadence/Shared/YogaImagePipeline.swift")
        #expect(pipeline.contains("NSCache<NSString, CachedImage>"))
        #expect(pipeline.contains("didReceiveMemoryWarningNotification"))
        #expect(pipeline.contains("Task.detached(priority: .userInitiated)"))
        #expect(pipeline.contains("actor YogaImageDecoder"))
        #expect(pipeline.contains("ImageBitmapDecoder.decode"))
        #expect(!pipeline.contains("withTaskCancellationHandler"))
        #expect(pipeline.contains("inFlight"))

        let decoder = try source("Cadence/Cadence/Shared/DecodedImageBitmap.swift")
        #expect(decoder.contains("CGImageSourceCreateThumbnailAtIndex"))
        #expect(decoder.contains("kCGImageSourceCreateThumbnailWithTransform"))
        #expect(decoder.contains("kCGImageSourceShouldCacheImmediately"))
        #expect(decoder.contains("struct DecodedImageBitmap: Sendable"))
    }

    @Test func yogaLibrariesPreparePlansAndSearchIndexesOffBody() throws {
        let core = try source("CadenceCore/Sources/CadenceCore/Yoga/YogaLibraryPresentation.swift")
        #expect(core.contains("struct YogaPoseSearchIndex: Sendable"))
        #expect(core.contains("struct YogaLibraryPresentation: Sendable"))
        #expect(core.contains("func poses(matching query: String)"))

        let home = try source("Cadence/Cadence/Features/Yoga/YogaHomeView.swift")
        #expect(home.contains("Task.detached(priority: .userInitiated)"))
        #expect(home.contains("YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)"))
        #expect(home.contains("prepared?.customPlan(for: routine.id)"))
        #expect(home.contains("prepared?.builtInPlans"))
        #expect(!home.contains("try? CustomYogaRoutineStore.plan(for: routine"))

        let start = try source("Cadence/Cadence/Features/Yoga/YogaStartView.swift")
        #expect(start.contains("YogaLibraryPresentation(catalog: base"))
        #expect(start.contains("prepared.customPlans.map"))
        #expect(!start.contains("CustomYogaRoutineStore.plan"))

        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarYogaPickerView.swift")
        #expect(calendar.contains("YogaLibraryPresentation(catalog: base"))
        #expect(calendar.contains("prepared?.builtInPlans"))
        #expect(calendar.contains("prepared?.customPlan(for: routine.id)"))
        #expect(!calendar.contains("YogaRoutinePlanBuilder.plans"))

        let choices = try source("Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift")
        #expect(choices.contains("YogaLibraryPresentation(catalog: catalog"))
        #expect(choices.contains("prepared?.builtInPlans"))
        #expect(choices.contains("prepared?.customPlan(for: routine.id)"))
        #expect(!choices.contains("YogaRoutinePlanBuilder.plans"))

        let find = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Yoga.swift")
        #expect(find.contains("yogaPrepared?.catalog"))
        #expect(find.contains("func prepareYogaLibrary() async"))
        #expect(find.contains("Task.detached(priority: .userInitiated)"))
        #expect(find.contains("prepared.poseIndex.poses(matching: query)"))
        #expect(find.contains("prepared.filteredBuiltInPlans(matching: query)"))
        #expect(find.contains("prepared.customPlan(for: routine.id)"))
        #expect(!find.contains("YogaRoutinePlanBuilder.plans"))
        #expect(!find.contains("try? CustomYogaRoutineStore.plan"))

        let picker = try source("Cadence/Cadence/Features/Yoga/YogaPosePickerView.swift")
        #expect(picker.contains("YogaPoseSearchIndex"))
        #expect(picker.contains("Task.detached(priority: .userInitiated)"))
        #expect(!picker.contains("poses.sorted"))
    }

    @Test func editFormsDecodeSelectedPhotosOffMain() throws {
        for path in [
            "Cadence/Cadence/Features/Yoga/CustomYogaPoseEditView.swift",
            "Cadence/Cadence/Features/Train/CustomExerciseEditView.swift",
        ] {
            let text = try source(path)
            #expect(!text.contains("UIImage(data:"), "\(path) decodes selected photo data in body")
            #expect(text.contains("ImageBitmapDecoder.decode"), "\(path) must decode off-main")
            #expect(text.contains("makeCGImage()"), "\(path) must create CGImage on main")
        }
        let pose = try source("Cadence/Cadence/Features/Yoga/CustomYogaPoseEditView.swift")
        #expect(pose.contains(".task(id: imageKey)"))
        let exercise = try source("Cadence/Cadence/Features/Train/CustomExerciseEditView.swift")
        #expect(exercise.contains(".task(id: photoKey)"))
        #expect(exercise.contains("Task.detached(priority: .userInitiated) {\n                    CustomPhotoCompressor.compress(raw)"))
    }

    @Test func prTimelinePreparationAndShareRenderingAreLazyAndOffMain() throws {
        let view = try source("Cadence/Cadence/Features/Progress/PRTimelineView.swift")
        #expect(view.contains("PRTimelinePrepared.make(events: events, unit: unit)"))
        #expect(view.contains("Task.detached(priority: .userInitiated)"))
        #expect(view.contains("PRSharePayload"))
        #expect(view.contains("ShareLink(item: PRSharePayload("))
        let body = try chunk(view, from: "var body: some View", to: "private var exercisePicker")
        #expect(!body.contains("PRTimelinePresenter.rows(events:"))
        #expect(!body.contains("ShareCardRenderer"))
        #expect(!body.contains("shareURL(for event:"))

        let renderer = try source("Cadence/Cadence/Features/Share/ShareCardRenderer.swift")
        #expect(renderer.contains("static func pngData(event:"))
        #expect(renderer.contains("renderer.uiImage?.pngData()"))

        let presenter = try source("CadenceCore/Sources/CadencePhoneFeatures/PRTimelinePresenter.swift")
        #expect(!presenter.contains("DateFormatter()"))
        #expect(presenter.contains("Date.FormatStyle.dateTime"))
        let timelineRow = try chunk(presenter, from: "public struct Row:", to: "/// Newest-first")
        #expect(timelineRow.contains("Sendable"))
    }

    @Test func exerciseProgressBuildsTrendOffMainOncePerInput() throws {
        let view = try source("Cadence/Cadence/Features/Progress/ExerciseProgressView.swift")
        #expect(view.contains("@State private var points: [WorkoutRepository.TrendPoint] = []"))
        #expect(view.contains("Task.detached(priority: .userInitiated)"))
        #expect(view.contains("ModelContext(container)"))
        #expect(view.contains("guard !Task.isCancelled else { return }"))
        #expect(!view.contains("private var points: [WorkoutRepository.TrendPoint] {\n        WorkoutRepository.trendSeries"))

        let detail = try source("Cadence/Cadence/Features/Train/ExerciseDetailView.swift")
        #expect(detail.contains("Task.detached(priority: .utility)"))
        #expect(detail.contains("ModelContext(container)"))
        #expect(!detail.contains("let points = WorkoutRepository.trendSeries(\n                for: exercise"))
    }

    @Test func healthKitCallbacksAggregateSamplesOffMain() throws {
        let provider = try source("Cadence/Cadence/Services/HealthKitProvider.swift")
        let avg = try chunk(provider, from: "private func dailyAverageFromSamples(",
                            to: "/// Per-day asleep hours")
        #expect(!avg.contains("let samples: [HKQuantitySample] = await"))
        #expect(avg.contains("var grouped: [Date: [Double]] = [:]"))
        #expect(avg.contains("cont.resume(returning: grouped.mapValues"))

        let sleep = try chunk(provider, from: "private func dailySleepHours(",
                              to: "// MARK: Workout ingest")
        #expect(!sleep.contains("let samples: [HKCategorySample] = await"))
        #expect(sleep.contains("for s in (samples as? [HKCategorySample]) ?? []"))

        let hr = try chunk(provider, from: "private func heartRateSamples(",
                           to: "/// Reads the GPS route")
        #expect(!hr.contains("let samples: [HKQuantitySample] = await"))
        #expect(hr.contains("HRSampling.downsample(points)"))

        let route = try chunk(provider, from: "private func routeSamples(",
                              to: "// MARK: Write summary strength workout")
        #expect(route.contains("accumulator.fixes.append(contentsOf:"))
        #expect(route.contains("Task.detached(priority: .utility)"))
        #expect(!route.contains("var locations: [CLLocation]"))
    }

    @Test func hrConnectDoesNotInvalidateTheScrollParentEverySecond() throws {
        let view = try source("Cadence/Cadence/Features/Shared/HRConnectView.swift")
        #expect(!view.contains("@State private var now = Date()"))
        #expect(!view.contains("now = Date()\n"))
        #expect(!view.contains("while !Task.isCancelled"))
        #expect(view.contains("TimelineView(.periodic(from: .now, by: 1))"))
        #expect(view.contains("sourcesCard(at: context.date)"))
        #expect(view.contains("if showsEstimateRow(at: context.date)"))
        #expect(view.contains("private func watchBPM(at date: Date)"))
    }

    @Test func listRowDateFormattersAreReplacedByValueFormatStyles() throws {
        for path in [
            "CadenceCore/Sources/CadencePhoneFeatures/PRTimelinePresenter.swift",
            "CadenceCore/Sources/CadencePhoneFeatures/ConsistencyHeatmapPresenter.swift",
            "CadenceCore/Sources/CadencePhoneFeatures/RedesignPhase5Presenters.swift",
            "CadenceCore/Sources/CadencePhoneFeatures/RedesignPhase3Presenters.swift",
        ] {
            let text = try source(path)
            #expect(!text.contains("DateFormatter()"), "\(path) allocates a formatter in row rendering")
            #expect(text.contains("Date.FormatStyle.dateTime"))
        }
    }
}
