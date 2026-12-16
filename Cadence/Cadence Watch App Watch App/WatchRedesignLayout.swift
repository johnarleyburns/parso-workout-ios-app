import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

private struct WatchMetricWidthKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

private struct WatchMetricAvailableKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct WatchMetricCandidate: View {
    let text: String
    let baseSize: CGFloat
    let id: Int

    var body: some View {
        WatchMetricText(text: text, baseSize: baseSize)
            .fixedSize()
            .hidden()
            .background(GeometryReader { proxy in
                Color.clear.preference(key: WatchMetricWidthKey.self, value: [id: proxy.size.width])
            })
    }
}

/// Live metric that measures the fully formatted text and chooses the largest
/// WorkoutLayoutPolicy display role that actually fits, wrapping the complete
/// value/unit at the final candidate.
struct WatchFittedMetric: View {
    let text: String
    var baseSize: CGFloat = 44
    var color: Color = WatchTone.primary

    @State private var widths: [Int: CGFloat] = [:]
    @State private var available: CGFloat = 0

    var body: some View {
        let parts = WorkoutLayoutPolicy.splitMetric(text)
        let measured = WorkoutLayoutPolicy.MetricWidths(
            display44: Double(widths[0] ?? 0),
            display36: Double(widths[1] ?? 0),
            display30: Double(widths[2] ?? 0),
            title: Double(widths[3] ?? 0),
            wrapped: Double(widths[4] ?? 0))
        let role = WorkoutLayoutPolicy.metricRole(availableWidth: Double(available), measured: measured)
        selected(role, parts: parts)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .background(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    WatchMetricCandidate(text: text, baseSize: 44, id: 0)
                    WatchMetricCandidate(text: text, baseSize: 36, id: 1)
                    WatchMetricCandidate(text: text, baseSize: 30, id: 2)
                    titleText(parts.text)
                        .fixedSize()
                        .hidden()
                        .background(GeometryReader { proxy in
                            Color.clear.preference(key: WatchMetricWidthKey.self, value: [3: proxy.size.width])
                        })
                    wrappedText(parts)
                        .fixedSize()
                        .hidden()
                        .background(GeometryReader { proxy in
                            Color.clear.preference(key: WatchMetricWidthKey.self, value: [4: proxy.size.width])
                        })
                }
                .frame(width: 0, height: 0, alignment: .topLeading)
                .clipped()
                .allowsHitTesting(false)
            }
            .background(GeometryReader { proxy in
                Color.clear.preference(key: WatchMetricAvailableKey.self, value: proxy.size.width)
            })
            .onPreferenceChange(WatchMetricWidthKey.self) { widths = $0 }
            .onPreferenceChange(WatchMetricAvailableKey.self) { available = $0 }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(text))
    }

    @ViewBuilder
    private func selected(_ role: WorkoutLayoutPolicy.MetricRole,
                          parts: WorkoutLayoutPolicy.MetricParts) -> some View {
        switch role {
        case .display44:
            WatchMetricText(text: text, baseSize: baseSize)
        case .display36:
            WatchMetricText(text: text, baseSize: 36)
        case .display30:
            WatchMetricText(text: text, baseSize: 30)
        case .title:
            titleText(parts.text)
        case .wrapped:
            wrappedText(parts)
        }
    }

    private func titleText(_ value: String) -> some View {
        Text(verbatim: value)
            .font(WatchType.title)
            .monospacedDigit()
            .lineLimit(1)
    }

    private func wrappedText(_ parts: WorkoutLayoutPolicy.MetricParts) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(WorkoutLayoutPolicy.wrappedLines(for: text).enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .font(WatchType.title)
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(parts.text))
    }
}

/// Chips flow to the next measured line in source order instead of a fixed grid.
struct WatchFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: max(0, widest), height: max(0, y + rowHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(width: size.width, height: size.height))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Two Watch metric fields share 56:44 of the available width when both keep
/// their intrinsic content; otherwise they stack vertically.
struct WatchSetFieldsLayout: Layout {
    var spacing: CGFloat = 4
    var stacked = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count >= 2 else {
            return subviews.first?.sizeThatFits(proposal) ?? .zero
        }
        let width = proposal.width ?? 0
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let stacked = stacked || stackedFallback(width: width, sizes: sizes)
        if stacked {
            let height = sizes[0].height + spacing + sizes[1].height
            return CGSize(width: width > 0 ? width : max(sizes[0].width, sizes[1].width), height: height)
        }
        return CGSize(width: width, height: max(sizes[0].height, sizes[1].height, 44))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count >= 2 else {
            subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: proposal)
            return
        }
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        if stacked || stackedFallback(width: bounds.width, sizes: sizes) {
            let firstHeight = max(sizes[0].height, 44)
            let secondHeight = max(sizes[1].height, 44)
            subviews[0].place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: firstHeight))
            subviews[1].place(at: CGPoint(x: bounds.minX, y: bounds.minY + firstHeight + spacing),
                              anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: secondHeight))
            return
        }
        let usable = max(0, bounds.width - spacing)
        let weightWidth = usable * 0.56
        let repsWidth = usable - weightWidth
        let height = max(sizes[0].height, sizes[1].height, 44)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(width: weightWidth, height: height))
        subviews[1].place(at: CGPoint(x: bounds.minX + weightWidth + spacing, y: bounds.minY),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(width: repsWidth, height: height))
    }

    private func stackedFallback(width: CGFloat, sizes: [CGSize]) -> Bool {
        guard width > 0, sizes.count >= 2 else { return false }
        let usable = max(0, width - spacing)
        return sizes[0].width > usable * 0.56 || sizes[1].width > usable * 0.44
    }
}

/// Bottom triple actions: three equal positions only at >=140 pt inner width;
/// narrower layouts put minus/plus on a row and the primary action full width.
struct WatchTripleActionLayout: Layout {
    var gap: CGFloat = 4
    var singleHeight: CGFloat = 48
    var splitHeight: CGFloat = 44

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let row = WorkoutLayoutPolicy.actionRowLayout(innerWidth: Double(max(0, width)))
        let height = row == .single ? singleHeight : splitHeight * 2 + gap
        return CGSize(width: width > 0 ? width : 140, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count >= 3 else { return }
        let row = WorkoutLayoutPolicy.actionRowLayout(innerWidth: Double(max(0, bounds.width)))
        if row == .single {
            let centerWidth = min(68, max(44, bounds.width - gap * 2 - 88))
            let outerWidth = max(44, (bounds.width - centerWidth - gap * 2) / 2)
            let outerHeight = max(44, min(singleHeight, bounds.height))
            let centerHeight = max(44, min(singleHeight, bounds.height))
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY - outerHeight / 2),
                              anchor: .topLeading,
                              proposal: ProposedViewSize(width: outerWidth, height: outerHeight))
            subviews[1].place(at: CGPoint(x: bounds.minX + outerWidth + gap, y: bounds.midY - centerHeight / 2),
                              anchor: .topLeading,
                              proposal: ProposedViewSize(width: centerWidth, height: centerHeight))
            subviews[2].place(at: CGPoint(x: bounds.maxX - outerWidth, y: bounds.midY - outerHeight / 2),
                              anchor: .topLeading,
                              proposal: ProposedViewSize(width: outerWidth, height: outerHeight))
            return
        }
        let sideWidth = max(44, (bounds.width - gap) / 2)
        subviews[0].place(at: bounds.origin, anchor: .topLeading,
                          proposal: ProposedViewSize(width: sideWidth, height: splitHeight))
        subviews[1].place(at: CGPoint(x: bounds.minX, y: bounds.minY + splitHeight + gap),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(width: bounds.width, height: splitHeight))
        subviews[2].place(at: CGPoint(x: bounds.maxX - sideWidth, y: bounds.minY),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(width: sideWidth, height: splitHeight))
    }
}

/// Proportional phase/round segments; falls back to one proportional capsule
/// when a segment would be narrower than 4 pt.
struct WatchSegmentProgressBar: View {
    let totalSegments: Int
    let currentSegment: Int
    let segmentProgress: Double
    let overallProgress: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let count = max(1, totalSegments)
            let spacing: CGFloat = 2
            let segmentWidth = (proxy.size.width - CGFloat(count - 1) * spacing) / CGFloat(count)
            if segmentWidth < 4 {
                singleBar(width: proxy.size.width)
            } else {
                HStack(spacing: spacing) {
                    ForEach(0..<count, id: \.self) { index in
                        Capsule()
                            .fill(fill(for: index))
                            .frame(height: 4)
                    }
                }
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    private func singleBar(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.16))
            Capsule()
                .fill(tint)
                .frame(width: max(0, min(1, overallProgress)) * width)
        }
        .frame(height: 4)
    }

    private func fill(for index: Int) -> Color {
        if index < currentSegment { return tint.opacity(0.45) }
        if index == currentSegment {
            let progress = min(1, max(0, segmentProgress))
            if progress >= 0.5 { return tint.opacity(progress) }
            return Color.white.opacity(0.22)
        }
        return Color.white.opacity(0.16)
    }
}
