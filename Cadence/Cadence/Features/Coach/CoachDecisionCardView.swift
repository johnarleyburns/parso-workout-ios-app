import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct CoachDecisionCardView: View {
    let decision: CoachDecision
    let addOnRecommendation: CoachAddOnRecommendation
    let topInsight: Insight?
    var onStart: (CoachSession) -> Void
    var onAddOn: (CoachSession, CoachAddOnStatus) -> Void = { _, _ in }
    var onSeeInsights: () -> Void
    var onPreferences: () -> Void
    var onPickAlternative: () -> Void = {}
    var onFixCustomExercises: () -> Void = {}
    var onStrengthAnyway: () -> Void = {}
    var onSwapComponent: (CoachSession) -> Void = { _ in }
    var onInsightAction: ((Insight.Action) -> Void)? = nil
    /// Phase B: true when a strength event was completed today (from actual log data).
    var hasTodayStrengthCompleted: Bool = false
    /// Phase B: exercise names from completed strength today, deduped, newest first.
    var todayLoggedExerciseNames: [String] = []

    @State var warningsExpanded = false
    @State var addOnsExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            header
            hero
            if !isCompleteState {
                gatesAndWarnings
            }
            if isCompleteState {
                completeState
            } else if decision.todayPlannedRecommendations.count > 1 {
                // Two-a-day: show each planned workout as an independent row with
                // its own Start button. The scored primary's CTA is replaced by
                // this stack.
                twoADayStack
            } else {
                primaryActions
            }
            if let topInsight {
                Divider().padding(.top, 2)
                insightFooter(topInsight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coach.card")
    }

    private var header: some View {
        HStack(spacing: CadenceTheme.rowTextGap) {
            Image(systemName: stateIcon)
                .cadenceFont(.caption)
                .accessibilityHidden(true)
            Text("COACH · \(stateKind)")
                .cadenceFont(.captionSemibold).tracking(1.2)
            Spacer(minLength: 0)
            Button { onPreferences() } label: {
                Image(systemName: "slider.horizontal.3")
                    .cadenceFont(.bodySemibold)
                    .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.card.preferences")
            .accessibilityLabel("Coach preferences")
        }
        .foregroundStyle(stateColor)
    }

    private var hero: some View {
        HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
            if stateKind == "RECOVERY" || stateKind == "REST" {
                ZStack {
                    Circle()
                        .fill(stateColor)
                        .frame(width: 40, height: 40)
                    Image(systemName: isCompleteState ? "checkmark.circle.fill" : "checkmark")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.onAccent)
                }
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(heroTitle)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coach.card.heroTitle")
                Text(heroSubtitle)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("coach.card.heroSubtitle")
            }
        }
    }

    @ViewBuilder
    private var gatesAndWarnings: some View {
        if !recoveryChips.isEmpty {
            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                ForEach(recoveryChips, id: \.0) { label, _ in
                    VStack(spacing: 2) {
                        Text(label).cadenceFont(.caption).bold()
                        Text("recovering").cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(CadenceTheme.raisedSurface,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }

        if !decision.warnings.isEmpty {
            Button {
                withAnimation(.easeOut(duration: 0.16)) { warningsExpanded.toggle() }
            } label: {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text("Coach notes (\(decision.warnings.count))")
                    Spacer(minLength: 0)
                }
                .cadenceFont(.captionMedium)
                .foregroundStyle(CadenceTheme.warning)
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if warningsExpanded {
                ForEach(decision.warnings) { w in
                    VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                        Text(w.message)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        CoachSourcesLink(citationIds: w.citationIds,
                                         identifier: "coach.card.warnings.science")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .transition(.opacity)
            }
        }

        if let nextEligible = nextEligibleTime {
            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Next hard strength").cadenceFont(.caption).bold()
                    Text(nextEligible).cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .padding(.vertical, 4)
            .accessibilityIdentifier("coach.card.nextEligible")
        }

        if let structure = sessionStructureFact {
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                HStack(spacing: 6) {
                    Image(systemName: "square.grid.2x2")
                    Text("\(structure.title): \(structure.value)")
                        .cadenceFont(.captionMedium)
                }
                .foregroundStyle(CadenceTheme.textSecondary)
                if let detail = structure.detail {
                    Text(detail)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                CoachSourcesLink(citationIds: structure.citationIds,
                                 identifier: "coach.card.structure.science")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("coach.card.sessionStructure")
        }
    }

    private var completeState: some View {
        VStack(spacing: CadenceTheme.bottomBarGap) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Plan followed")
            }
            .cadenceFont(.bodySemibold)
            .foregroundStyle(CadenceTheme.onAccent)
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.actionMinHeight)
            .background(stateColor, in: Capsule())
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("coach.card.completeBanner")
            .accessibilityLabel("Plan followed — today's session done")

            if let primary = addOnRecommendation.primaryOption, primary.status == .encouraged {
                CoachAddOnButton(option: primary) { onAddOn(primary.session, primary.status) }
            }

            if !addOnRecommendation.secondaryOptions.isEmpty {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { addOnsExpanded.toggle() }
                } label: {
                    HStack {
                        Image(systemName: addOnsExpanded ? "chevron.up" : "plus.circle")
                        Text("Choose extra workout")
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
            }

            if addOnsExpanded {
                ForEach(addOnRecommendation.secondaryOptions) { option in
                    CoachAddOnButton(option: option) { onAddOn(option.session, option.status) }
                }
            }
        }
    }

    private var primaryActions: some View {
        VStack(spacing: CadenceTheme.bottomBarGap) {
            Button { onStart(decision.primary) } label: {
                Label(ctaLabel, systemImage: ctaSymbol)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle(tint: stateColor))
            .accessibilityIdentifier("home.coachStart")
            .accessibilityLabel(ctaLabel)

            if showsAlternativesLink {
                Button { onPickAlternative() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .cadenceFont(.captionSemibold)
                        Text("Not feeling it? Pick another")
                    }
                    .cadenceFont(.captionMedium)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("coach.card.pickAlternative")
                .accessibilityLabel("Pick an alternative workout")
            }

            if showsStrengthAnywayLink {
                Button { onStrengthAnyway() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "dumbbell")
                            .cadenceFont(.captionSemibold)
                        Text("Want to lift? Build a strength session")
                    }
                    .cadenceFont(.captionMedium)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("coach.card.strengthAnyway")
                .accessibilityLabel("Build a strength session anyway")
            }
        }
    }

    private func insightFooter(_ topInsight: Insight) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                Image(systemName: topInsight.kind.symbol)
                    .cadenceFont(.body)
                    .foregroundStyle(topInsight.severity.tint)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    Text(topInsight.title)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(topInsight.message)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button { onSeeInsights() } label: {
                HStack(spacing: 4) {
                    Text("More insights")
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                }
                .cadenceFont(.captionMedium)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.card.insights")

            if topInsight.kind == .exerciseDefinition {
                Button { onFixCustomExercises() } label: {
                    Label("Fix in Settings", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
            }

            if let action = topInsight.action, let onAction = onInsightAction {
                Button { onAction(action) } label: {
                    switch action {
                    case .addGapsToPlan:
                        Label("Add these gaps to my planned workouts", systemImage: "plus.circle")
                    case .revertToSafePlan:
                        Label("Back to safe planning", systemImage: "arrow.uturn.backward")
                    }
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
            }
        }
    }
}
