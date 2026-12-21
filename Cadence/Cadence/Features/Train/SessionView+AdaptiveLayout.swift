import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    /// Phone keeps one scrolling column; tablet uses the leading exercise list
    /// and the expanded detail on the trailing side. Both share the same state.
    var sessionAdaptiveBody: some View {
        GeometryReader { proxy in
            let layout = DashboardLayoutPolicy.resolve(
                availableWidth: proxy.size.width,
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
            Group {
                if usesStrengthFocusFlow {
                    strengthFocusAdaptiveLayout(layout,
                                               compactHeight: proxy.size.height < 750)
                } else if layout.columns == 2, let leadingWidth = layout.leadingWidth {
                    VStack(alignment: .leading, spacing: 0) {
                        sessionStatusGroup
                            .padding(.top, CadenceTheme.pageTopInset)
                            .frame(maxWidth: layout.insideWidth, alignment: .leading)
                        HStack(alignment: .top, spacing: layout.columnGap) {
                            ScrollView {
                                sessionTabletLeadingColumn
                            }
                            .frame(width: leadingWidth)
                            ScrollView {
                                sessionTabletDetailColumn
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                    .frame(width: layout.insideWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, layout.pagePadding)
                } else {
                    ScrollView { scrollContent }
                        .frame(maxWidth: layout.insideWidth, alignment: .leading)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, layout.pagePadding)
                }
            }
        }
        .background((usesStrengthFocusFlow ? CadenceTheme.background : CadenceTheme.groupedSurface)
            .ignoresSafeArea())
    }

    @ViewBuilder
    var sessionHeaderBanners: some View {
        if isManualLog { loggedDateBanner }
        if active.strengthSession?.id != session.id && !isManualLog {
            editableMetadataRow
        }
        if hasPartners { partnerRosterStrip }
        if let plan { planBanner(plan) }
    }

    @ViewBuilder
    var sessionEmptyActions: some View {
        if isEmptySession {
            CadenceActionButton(title: String(localized: "Use a Workout Routine"),
                                systemImage: "list.bullet.rectangle.portrait") {
                routinePickerPresented = true
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("session.useRoutine")

            CadenceActionButton(title: String(localized: "Use Previous Workout"),
                                systemImage: "clock.arrow.circlepath",
                                emphasis: .secondary) {
                usePreviousPresented = true
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("session.usePrevious")

            ContentUnavailableView("Empty workout",
                                   systemImage: "dumbbell",
                                   description: Text("Use a routine, a previous workout, or add exercises below."))
        }
    }

    @ViewBuilder
    var sessionExerciseList: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            ForEach(cache.state.contexts, id: \.exerciseID) { ctx in
                exerciseCardView(for: ctx)
                    .id(ctx.exerciseID)
            }
            ForEach(plannedOnlyNames.filter { name in
                !cache.state.contexts.contains {
                    $0.name.caseInsensitiveCompare(name) == .orderedSame
                }
            }, id: \.self) { name in
                plannedCard(name)
            }
        }
    }

    @ViewBuilder
    var sessionTabletLeadingColumn: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            sessionHeaderBanners
            sessionEmptyActions
            VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                ForEach(cache.state.contexts, id: \.exerciseID) { ctx in
                    tabletExerciseRow(ctx)
                        .id(ctx.exerciseID)
                }
                ForEach(plannedOnlyNames.filter { name in
                    !cache.state.contexts.contains {
                        $0.name.caseInsensitiveCompare(name) == .orderedSame
                    }
                }, id: \.self) { name in
                    plannedCard(name)
                }
            }
            addExerciseSection
            if !isActiveSession && isManualLog {
                CadenceActionButton(title: String(localized: "Done"), systemImage: "checkmark") {
                    finishManualLog()
                }
                .accessibilityIdentifier("log.done")
            }
        }
        .padding(.top, CadenceTheme.pageTopInset)
        .padding(.bottom, CadenceTheme.pageBottomInset)
        .accessibilityRotor("Exercises", entries: cache.state.contexts,
                            entryID: \.exerciseID, entryLabel: \.name)
    }

    @ViewBuilder
    var sessionTabletDetailColumn: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            let contexts = cache.state.contexts
            let idsByKey = Dictionary(uniqueKeysWithValues: contexts.map {
                ($0.exerciseID.uuidString, $0.exerciseID)
            })
            let availableKeys = contexts.map(\.exerciseID.uuidString)
            if let activeKey = DashboardLayoutPolicy.activeDetail(
                selected: expandedExerciseID?.uuidString,
                available: availableKeys,
                nonDestructive: Set(availableKeys)),
               let activeID = idsByKey[activeKey],
               let ctx = contexts.first(where: { $0.exerciseID == activeID }) {
                exerciseCardView(for: ctx, forcedExpansion: true)
            } else {
                ContentUnavailableView("Empty workout",
                                       systemImage: "dumbbell",
                                       description: Text("Use a routine, a previous workout, or add exercises below."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.top, CadenceTheme.pageTopInset)
        .padding(.bottom, CadenceTheme.pageBottomInset)
    }

    private func tabletExerciseRow(_ ctx: SessionRenderModel.ExerciseContext) -> some View {
        let isSelected = expandedExerciseID == ctx.exerciseID
        let isActive = activeExerciseID == ctx.exerciseID
        return Button {
            toggleInspection(ctx.exerciseID)
        } label: {
            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(ctx.name.localizedExerciseName)
                            .font(CadenceType.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if isActive {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(CadenceType.caption)
                                .foregroundStyle(CadenceTheme.accentText)
                                .accessibilityHidden(true)
                        }
                    }
                    Text(SessionRenderModel.collapsedLine(context: ctx, unit: settings.unit))
                        .font(CadenceType.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "chevron.up" : "chevron.down")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .padding(.vertical, CadenceTheme.rowVerticalPadding)
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            .background(isSelected ? CadenceTheme.raisedSurface : CadenceTheme.surface,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("session.tablet.exercise.\(ctx.name)")
        .accessibilityLabel("\(ctx.name), \(SessionRenderModel.collapsedLine(context: ctx, unit: settings.unit))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
