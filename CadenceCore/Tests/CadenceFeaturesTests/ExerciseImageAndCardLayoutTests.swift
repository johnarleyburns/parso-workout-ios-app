import Foundation
import Testing
import CadencePhoneFeatures

struct ExerciseImageAndCardLayoutTests {
    @Test func leadingThumbnailMatchesReferenceMetrics() {
        let regular = ExerciseThumbnailLayout.resolve(compact: false)
        #expect(regular.width == 66)
        #expect(regular.height == 44)
        #expect(regular.cornerRadius == 8)
        #expect(regular.leadingGap == 10)

        let compact = ExerciseThumbnailLayout.resolve(compact: true)
        #expect(compact.width == 54)
        #expect(compact.height == 44)
        #expect(compact.cornerRadius == 8)
        #expect(compact.leadingGap == 10)
    }

    @Test func expandedPhotoPairIsTwoEqualColumnsAtReferenceWidthAndNarrowWidths() {
        let reference = ExerciseCardLayoutPolicy.photoPair(cardWidth: 358)
        #expect(reference.spacing == 8)
        #expect(reference.innerGutter == 14)
        #expect(reference.preservesBothColumns)
        #expect(abs(reference.columnWidth - 161) <= 0.5)
        #expect(abs(reference.columnHeight - ExerciseCardLayoutPolicy.referencePhotoHeight) <= 0.5)
        #expect(reference.innerGutter * 2 + reference.columnWidth * 2 + reference.spacing == reference.cardWidth)

        let narrow = ExerciseCardLayoutPolicy.photoPair(cardWidth: 288)
        #expect(narrow.preservesBothColumns)
        #expect(narrow.columnWidth > 0)
        #expect(narrow.columnHeight > 0)
        #expect(abs(narrow.columnHeight - narrow.columnWidth / ExerciseCardLayoutPolicy.photoAspectRatio) < 0.01)
        #expect(narrow.columnWidth < reference.columnWidth)
    }

    @Test func muscleBandStacksLegendAtAccessibilitySizesAndKeepsBandHeight() {
        let standard = ExerciseCardLayoutPolicy.muscleBand(availableWidth: 330,
                                                           isAccessibilitySize: false)
        #expect(standard.height == 139)
        #expect(!standard.placesLegendBelow)

        let accessibility = ExerciseCardLayoutPolicy.muscleBand(availableWidth: 330,
                                                                isAccessibilitySize: true)
        #expect(accessibility.placesLegendBelow)
        #expect(accessibility.height > standard.height)

        let narrow = ExerciseCardLayoutPolicy.muscleBand(availableWidth: 240,
                                                         isAccessibilitySize: false)
        #expect(narrow.placesLegendBelow)
    }

    @Test func expandedCardOrdersDemonstrationBeforePriorResultAndSetEntry() {
        #expect(ExerciseCardLayoutPolicy.expandedSectionOrder == [
            .header, .photos, .muscles, .previousPerformance, .savedSets, .setEntry
        ])
    }

    @Test func imageCacheKeyVariesByEveryIdentityComponent() {
        let id = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let base = ExerciseImageCacheKey.make(
            slotID: "plan.row.1", exerciseID: id, imageName: "Bench_Press",
            assetRevision: "rev-1", position: 0, pointWidth: 66, pointHeight: 44, scale: 3)
        #expect(!base.isEmpty)
        #expect(base == ExerciseImageCacheKey.make(
            slotID: "plan.row.1", exerciseID: id, imageName: "Bench_Press",
            assetRevision: "rev-1", position: 0, pointWidth: 66, pointHeight: 44, scale: 3))
        let variants = [
            ExerciseImageCacheKey.make(slotID: "plan.row.2", exerciseID: id,
                                       imageName: "Bench_Press", assetRevision: "rev-1",
                                       position: 0, pointWidth: 66, pointHeight: 44, scale: 3),
            ExerciseImageCacheKey.make(slotID: "plan.row.1", exerciseID: UUID(),
                                       imageName: "Bench_Press", assetRevision: "rev-1",
                                       position: 0, pointWidth: 66, pointHeight: 44, scale: 3),
            ExerciseImageCacheKey.make(slotID: "plan.row.1", exerciseID: id,
                                       imageName: "Barbell_Row", assetRevision: "rev-1",
                                       position: 0, pointWidth: 66, pointHeight: 44, scale: 3),
            ExerciseImageCacheKey.make(slotID: "plan.row.1", exerciseID: id,
                                       imageName: "Bench_Press", assetRevision: "rev-2",
                                       position: 0, pointWidth: 66, pointHeight: 44, scale: 3),
            ExerciseImageCacheKey.make(slotID: "plan.row.1", exerciseID: id,
                                       imageName: "Bench_Press", assetRevision: "rev-1",
                                       position: 1, pointWidth: 66, pointHeight: 44, scale: 3),
            ExerciseImageCacheKey.make(slotID: "plan.row.1", exerciseID: id,
                                       imageName: "Bench_Press", assetRevision: "rev-1",
                                       position: 0, pointWidth: 161, pointHeight: 107, scale: 3),
            ExerciseImageCacheKey.make(slotID: "plan.row.1", exerciseID: id,
                                       imageName: "Bench_Press", assetRevision: "rev-1",
                                       position: 0, pointWidth: 66, pointHeight: 44, scale: 2)
        ]
        for variant in variants {
            #expect(variant != base)
        }
        #expect(Set(variants).count == variants.count)
    }

    @Test func imageCacheKeyQuantizesSubpixelGeometryJitter() {
        let id = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let base = ExerciseImageCacheKey.make(
            slotID: "exercise.photo.0", exerciseID: id, imageName: "Bench_Press",
            assetRevision: "rev-1", position: 0, pointWidth: 161, pointHeight: 107, scale: 3)
        let jitter = ExerciseImageCacheKey.make(
            slotID: "exercise.photo.0", exerciseID: id, imageName: "Bench_Press",
            assetRevision: "rev-1", position: 0,
            pointWidth: 161.0004, pointHeight: 106.9997, scale: 2.99999)
        #expect(jitter == base,
                "sub-pixel GeometryReader jitter must not restart the image task")
        let roundedUp = ExerciseImageCacheKey.make(
            slotID: "exercise.photo.0", exerciseID: id, imageName: "Bench_Press",
            assetRevision: "rev-1", position: 0, pointWidth: 162, pointHeight: 107, scale: 3)
        #expect(roundedUp != base)
        let scaleTwo = ExerciseImageCacheKey.make(
            slotID: "exercise.photo.0", exerciseID: id, imageName: "Bench_Press",
            assetRevision: "rev-1", position: 0, pointWidth: 161, pointHeight: 107, scale: 2)
        #expect(scaleTwo != base)
    }
}
