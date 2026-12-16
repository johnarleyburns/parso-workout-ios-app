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
                    Text(title).cadenceFont(.bodySemibold)
                    Text(subtitle).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer()
                Image(systemName: expanded.wrappedValue ? "chevron.up" : "chevron.down")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceCard()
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
                    .cadenceFont(.title)
                    .foregroundStyle(todayReadiness == nil ? .orange : .green)
                VStack(alignment: .leading, spacing: 3) {
                    Text(todayReadiness == nil ? "How are you feeling?" : "Today's readiness")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    if let todayReadiness {
                        Text(ReadinessCheckInPresenter.summary(for: todayReadiness))
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Text(ReadinessCheckInPresenter.detail(for: todayReadiness))
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textTertiary)
                    } else {
                        Text("Optional context for the coach")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(todayReadiness == nil
            ? "Add today's optional readiness check-in"
            : "Today's readiness: \(ReadinessCheckInPresenter.summary(for: todayReadiness!))")
        .accessibilityIdentifier("home.readiness")
    }
}
