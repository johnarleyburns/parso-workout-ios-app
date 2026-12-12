import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    func homeDetailDisclosure(title: String,
                              subtitle: String,
                              expanded: Binding<Bool>,
                              identifier: String) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.18)) { expanded.wrappedValue.toggle() }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(CadenceType.bodySemibold)
                    Text(subtitle).font(CadenceType.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: expanded.wrappedValue ? "chevron.up" : "chevron.down")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, LayoutMetrics.cardPadding)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .orange)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel("\(title), \(expanded.wrappedValue ? "expanded" : "collapsed")")
    }

    var readinessCard: some View {
        Button {
            Haptics.selection()
            readinessPresented = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: todayReadiness == nil ? "heart.text.square" : "checkmark.circle.fill")
                    .font(CadenceType.title)
                    .foregroundStyle(todayReadiness == nil ? .orange : .green)
                VStack(alignment: .leading, spacing: 3) {
                    Text(todayReadiness == nil ? "How are you feeling?" : "Today's readiness")
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(.primary)
                    if let todayReadiness {
                        Text(ReadinessCheckInPresenter.summary(for: todayReadiness))
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                        Text(ReadinessCheckInPresenter.detail(for: todayReadiness))
                            .font(CadenceType.caption)
                            .foregroundStyle(.tertiary)
                    } else {
                        Text("Optional context for the coach")
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceGlassBackground(
                in: RoundedRectangle(cornerRadius: 18, style: .continuous),
                tint: .orange,
                interactive: true,
                fallback: AnyShapeStyle(.orange.opacity(0.13)))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(todayReadiness == nil
            ? "Add today's optional readiness check-in"
            : "Today's readiness: \(ReadinessCheckInPresenter.summary(for: todayReadiness!))")
        .accessibilityIdentifier("home.readiness")
    }
}
