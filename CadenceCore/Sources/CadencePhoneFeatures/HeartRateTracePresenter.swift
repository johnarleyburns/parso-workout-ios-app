import CadenceCore
import Foundation

public struct HeartRatePoint: Equatable, Sendable {
    public let t: TimeInterval
    public let bpm: Double

    public init(t: TimeInterval, bpm: Double) {
        self.t = t
        self.bpm = bpm
    }
}

public struct HeartRateTraceSegment: Equatable, Sendable {
    public let points: [HeartRatePoint]
    public var start: TimeInterval { points.first?.t ?? 0 }
    public var end: TimeInterval { points.last?.t ?? 0 }
}

public struct HeartRateTraceSummary: Equatable, Sendable {
    public let sampleCount: Int
    public let averageBPM: Double?
    public let peakBPM: Double?
    public let segments: [HeartRateTraceSegment]
    public let zoneDurations: [Int: TimeInterval]
    public let singleSampleValue: String?
    public let explanationKey: String?

    public var showsChart: Bool { sampleCount > 1 && !segments.isEmpty }
}

public enum HeartRateTracePresenter {
    public static let defaultMaxGap: TimeInterval = 20

    public static func make(samples: [HeartRatePoint],
                            maxGap: TimeInterval = defaultMaxGap,
                            maxHR: Double) -> HeartRateTraceSummary {
        let valid = samples
            .filter { $0.t.isFinite && $0.t >= 0 && $0.bpm.isFinite && $0.bpm >= 30 && $0.bpm <= 240 }
            .sorted { $0.t < $1.t }
        guard !valid.isEmpty else {
            return HeartRateTraceSummary(
                sampleCount: 0, averageBPM: nil, peakBPM: nil,
                segments: [], zoneDurations: [:], singleSampleValue: nil,
                explanationKey: "summary.hrChart.empty")
        }
        var segments: [HeartRateTraceSegment] = []
        var current: [HeartRatePoint] = [valid[0]]
        for point in valid.dropFirst() {
            if let previous = current.last, point.t - previous.t > maxGap, point.t > previous.t {
                segments.append(HeartRateTraceSegment(points: current))
                current = [point]
            } else {
                current.append(point)
            }
        }
        segments.append(HeartRateTraceSegment(points: current))

        let average = valid.reduce(0) { $0 + $1.bpm } / Double(valid.count)
        let peak = valid.map(\.bpm).max()
        var zoneDurations: [Int: TimeInterval] = [:]
        for segment in segments where segment.points.count > 1 {
            for (index, point) in segment.points.enumerated() where index > 0 {
                let previous = segment.points[index - 1]
                let delta = max(0, point.t - previous.t)
                guard delta > 0 else { continue }
                let zone = CardioMath.hrZone(bpm: previous.bpm, maxHR: maxHR)
                zoneDurations[zone, default: 0] += delta
            }
        }
        let single = valid.count == 1
            ? "\(Int((valid[0].bpm).rounded())) bpm"
            : nil
        return HeartRateTraceSummary(
            sampleCount: valid.count,
            averageBPM: average,
            peakBPM: peak,
            segments: segments,
            zoneDurations: zoneDurations,
            singleSampleValue: single,
            explanationKey: nil)
    }
}
