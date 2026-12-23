import SwiftUI
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    @ViewBuilder
    func strengthFocusAdaptiveLayout(_ layout: DashboardLayoutPolicy.Layout,
                                     compactHeight: Bool) -> some View {
        strengthFocusSheets(
            strengthFocusLayout(layout, compactHeight: compactHeight)
                .task(id: strengthFocusSyncIdentity) { syncStrengthFocusDraft() }
        )
    }

    @ViewBuilder
    func strengthFocusLayout(_ layout: DashboardLayoutPolicy.Layout,
                             compactHeight: Bool) -> some View {
        if layout.columns == 2, let leadingWidth = layout.leadingWidth {
            VStack(spacing: 0) {
                strengthTopBar
                    .padding(.horizontal, layout.pagePadding)
                    .padding(.top, 8)
                    .frame(maxWidth: layout.insideWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                HStack(alignment: .top, spacing: layout.columnGap) {
                    ScrollView {
                        strengthTabletPlanColumn
                            .padding(.top, 12)
                            .padding(.bottom, CadenceTheme.pageBottomInset)
                    }
                    .frame(width: leadingWidth)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            if hasPartners {
                                partnerFocusTurnBanner
                                    .padding(.horizontal, layout.pagePadding)
                            }
                            strengthFocusMainContent(isLarge: true,
                                                     compactHeight: compactHeight)
                                .padding(.top, hasPartners ? 0 : 12)
                                .padding(.bottom, CadenceTheme.pageBottomInset)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(width: layout.insideWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.pagePadding)
            }
        } else {
            VStack(spacing: 0) {
                strengthTopBar
                    .padding(.horizontal, layout.pagePadding)
                    .padding(.top, 8)
                    .frame(maxWidth: layout.insideWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if hasPartners {
                            partnerFocusTurnBanner
                        }
                        strengthFocusMainContent(isLarge: false,
                                                 compactHeight: compactHeight)
                            .padding(.bottom, CadenceTheme.pageBottomInset)
                    }
                }
                .frame(maxWidth: layout.insideWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.pagePadding)
            }
        }
    }

    var strengthTopBar: some View {
        StrengthFocusTopBar(
            segments: strengthTopBarSegments(),
            planAccessibilityLabel: strengthPlanAccessibilityLabel,
            onPlan: {
                strengthPlanEditing = false
                strengthPlanPresented = true
            },
            onOptions: { strengthOptionsPresented = true })
    }

    @ViewBuilder
    func strengthFocusMainContent(isLarge: Bool, compactHeight: Bool) -> some View {
        if strengthRestVisible, let logged = strengthSetFlow.loggedSet {
            let nextUp = strengthRestNextUp()
            StrengthRestSurface(
                rest: rest,
                restState: logged,
                nextExercise: nextUp?.exercise,
                nextSetText: nextUp?.setText,
                showsEffort: settings.showStrengthEffort,
                effortMode: lastEffortMode,
                selectedRPE: logged.effortRPE,
                onAdd30: {
                    rest.add(30)
                    syncRestEnd(to: rest.endsAt)
                },
                onSelectEffort: { choice in selectStrengthRestEffort(choice) },
                onSelectEffortMode: { mode in setStrengthEffortMode(mode) },
                onOpenNextExercise: {
                    if let next = nextUp?.exercise {
                        starRestNextExerciseDetail(next)
                    }
                },
                onAddExercise: { presentStrengthAdd(fromPlan: false) },
                onComplete: {
                    timers.beginWork(now: Date())
                    Haptics.restComplete()
                    UIAccessibility.post(
                        notification: .announcement,
                        argument: String(localized: "Rest complete. Ready for the next set."))
                },
                onChange: { syncRestEnd(to: $0) })
        } else if let draft = strengthFocusDraft,
                  let exercise = strengthFocusExercise() {
            StrengthSetCardSurface(
                exercise: exercise,
                draft: draft,
                plateCaption: strengthPlateCaption(for: draft),
                showsLastTime: strengthHasLastTime(for: draft),
                showsPlates: draft.isBarbell,
                isEditing: draft.editingSetID != nil,
                isLarge: isLarge,
                isCompactHeight: compactHeight,
                onTapHowTo: { openStrengthHowTo(for: exercise) },
                onDecreaseWeight: { strengthStepWeight(direction: -1) },
                onIncreaseWeight: { strengthStepWeight(direction: 1) },
                onTapWeight: {
                    strengthKeypadMode = .weight
                    strengthKeypadPresented = true
                },
                onDecreaseReps: { strengthStepReps(by: -1) },
                onIncreaseReps: { strengthStepReps(by: 1) },
                onTapReps: {
                    strengthKeypadMode = .reps
                    strengthKeypadPresented = true
                },
                onTapLastTime: { strengthLastTimePresented = true },
                onTapPlates: { strengthPlatesPresented = true })
        } else if isEmptySession {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                sessionEmptyActions
                CadenceActionButton(title: String(localized: "Add exercise"),
                                    systemImage: "plus") {
                    presentStrengthAdd(fromPlan: false)
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("strength.focus.addExercise")
            }
            .padding(.top, CadenceTheme.pageTopInset)
        } else if !cache.state.contexts.isEmpty, nextPlannedTarget == nil {
            ContentUnavailableView("Workout complete",
                                   systemImage: "checkmark.circle.fill")
                .accessibilityIdentifier("strength.focus.complete")
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 180)
                .accessibilityIdentifier("strength.focus.loading")
        }
    }

    @ViewBuilder
    var strengthFocusBottomBar: some View {
        if strengthRestVisible, strengthSetFlow.loggedSet != nil {
            CadenceBottomBar {
                switch StrengthSetFlowRouter.restPrimaryAction(
                    contexts: cache.state.contexts) {
                case .finish:
                    CadencePrimaryButton(title: "Finish workout",
                                         tint: CadenceTheme.strength) {
                        showWorkoutCompletePrompt = true
                    }
                    .accessibilityIdentifier("strength.rest.finish")
                case .startSet(let number):
                    CadencePrimaryButton(title: LocalizedStringKey("Start set \(number)"),
                                         tint: CadenceTheme.strength) {
                        startStrengthNextSet()
                    }
                    .accessibilityIdentifier("strength.rest.startNext")
                }
            }
        } else if strengthFocusDraft != nil {
            CadenceBottomBar {
                CadencePrimaryButton(
                    title: strengthFocusEditingSetID == nil
                        ? LocalizedStringKey("Log set") : LocalizedStringKey("Save"),
                    tint: CadenceTheme.strength) {
                        logStrengthFocusSet()
                    }
                    .accessibilityIdentifier("strength.set.log")
            }
        } else if !isEmptySession {
            CadenceBottomBar {
                CadencePrimaryButton(title: "Finish workout",
                                     tint: CadenceTheme.strength) {
                    strengthFinishPresented = true
                }
                .accessibilityIdentifier("strength.focus.finish")
            }
        }
    }

    @ViewBuilder
    var strengthTabletPlanColumn: some View {
        let rows = strengthPlanRows()
        let exercisesByID = strengthPlanExercisesByID()
        let title = session.title.isEmpty ? String(localized: "Workout") : session.title
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: strengthPlanElapsedSubtitle)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    Button {
                        openStrengthSetsFromPlan(row.id)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(CadenceTheme.strength)
                                .opacity(row.status == .done ? 1 : 0)
                                .accessibilityHidden(true)
                            if let exercise = exercisesByID[row.id] {
                                ExerciseThumbnail(
                                    imageName: exercise.imageName
                                        ?? ExerciseLibrary.template(matching: exercise.name)?.imageName,
                                    exerciseID: exercise.id,
                                    customPhotoCount: exercise.customPhotoData.count,
                                    compact: true,
                                    slotID: "strength.tablet.plan",
                                    accessibilityIdentifierSuffix: exercise.id.uuidString)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: row.name)
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Text(verbatim: strengthPlanStatusText(row.status))
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, CadenceTheme.cardInset)
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider()
                }
                Button {
                    presentStrengthAdd(fromPlan: true)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus").cadenceFont(.bodySemibold)
                            .accessibilityHidden(true)
                        Text("Add exercise").cadenceFont(.bodyMedium)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(CadenceTheme.strength)
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
                .buttonStyle(.plain)
            }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            Button {
                strengthFinishPresented = true
            } label: {
                Text("Finish workout")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.destructive)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
            }
            .buttonStyle(.plain)
        }
    }

    var strengthPlanElapsedSubtitle: String {
        let done = cache.state.contexts.filter {
            $0.pendingSets.isEmpty && $0.sets.contains { !$0.isWarmup && $0.isOwnerSet }
        }.count
        let total = max(cache.state.contexts.count, 1)
        return "\(Format.duration(active.clock.elapsed())) · \(done) of \(total) exercises done"
    }
}
