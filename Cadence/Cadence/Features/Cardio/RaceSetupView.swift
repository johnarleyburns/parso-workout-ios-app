import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The one page before a triathlon: which race, where the swim is, heart rate, Start.
struct RaceSetupView: View {
    let onStart: (PhoneRaceSetup) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage("race.kind") private var kindRaw = MultisportRaceKind.triathlon.rawValue
    /// 0 is open water.
    @AppStorage("race.pool") private var pool = 0.0
    @State private var showingHR = false
    @State private var hrConnected = false

    private var kind: MultisportRaceKind { MultisportRaceKind(rawValue: kindRaw) ?? .triathlon }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                HStack {
                    CadenceCircleButton(systemImage: "chevron.left", label: "Back",
                                        accessibilityIdentifier: "race.back") { dismiss() }
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(verbatim: MultisportResult.name(kind))
                        .cadenceFont(.screenTitle)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("race.title")
                    Text(verbatim: plan).foregroundStyle(CadenceTheme.textSecondary)
                }
                pills {
                    ForEach(MultisportRaceKind.allCases) { option in
                        pill(MultisportResult.name(option), isOn: kind == option, id: option.rawValue) {
                            kindRaw = option.rawValue
                        }
                    }
                }
                if kind.legs.contains(.swim) {
                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Text("Swim in").cadenceFont(.bodySemibold).accessibilityAddTraits(.isHeader)
                        pills {
                            pill(String(localized: "Open water"), isOn: pool == 0, id: "openWater") { pool = 0 }
                            ForEach(WatchSwimSetup.poolLengths, id: \.self) { length in
                                pill(WatchSwimSetup.poolName(length), isOn: abs(pool - length) < 0.1,
                                     id: "pool.\(Int(length.rounded()))") { pool = length }
                            }
                        }
                    }
                }
                RedesignGroupedCard {
                    RedesignValueRow(title: "Heart rate",
                                     value: hrConnected ? String(localized: "Connected") : String(localized: "Connect"),
                                     identifier: "race.heartRate") { showingHR = true }
                }
                Text("Each sport is saved as its own workout. Tap Next when one ends, and the change is timed until you start the next.")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cadenceFont(.body)
            .foregroundStyle(CadenceTheme.textPrimary)
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadencePrimaryButton(title: "Start", tint: CadenceTheme.cardio) {
                Haptics.selection()
                onStart(PhoneRaceSetup(kind: kind, poolLengthMeters: pool > 0 ? pool : nil))
            }
            .accessibilityIdentifier("race.start")
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.bottom, CadenceTheme.pageBottomInset)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingHR) {
            HRConnectView(workoutType: .other, showsIntensityEstimate: false) { hasHR, _ in
                hrConnected = hasHR
                showingHR = false
            }
        }
        .accessibilityIdentifier("race.setup")
    }

    /// "Swim · T1 · Cycle · T2 · Run"
    private var plan: String {
        kind.legs.enumerated().map { index, type in
            index == 0 ? type.displayName : "T\(index) · \(type.displayName)"
        }.joined(separator: " · ")
    }

    private func pills(@ViewBuilder _ content: () -> some View) -> some View {
        CadenceFlowLayout(spacing: CadenceTheme.cardContentGap) { content() }
    }

    private func pill(_ title: String, isOn: Bool, id: String, choose: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            choose()
        } label: {
            Text(verbatim: title)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(isOn ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                .padding(.horizontal, 20)
                .frame(minHeight: 52)
                .background(isOn ? CadenceTheme.cardio : CadenceTheme.card, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("race.choice.\(id)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
