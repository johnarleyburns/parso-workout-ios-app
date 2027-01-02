import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Legacy detail cards kept reachable from the redesigned Progress details:
/// Load intensity, Effort, Readiness, and the shared card helper.
extension ProgressAnalyticsView {
    @ViewBuilder
    func progressQuestionContent(for question: ProgressQuestion) -> some View {
        switch question {
        case .strengthOverTime:
            strengthCard
        case .tests:
            VStack(alignment: .leading, spacing: 10) {
                NavigationLink { TestsView() } label: {
                    Label("Perform a Test…", systemImage: "checkmark.seal")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("progress.performTest")
                testResultsCard
            }
        case .personalRecords:
            PRTimelineView(events: preparedPREvents)
        case .intensity:
            intensityCard
        case .effort:
            effortCard
        case .readiness:
            readinessCard
        case .consistency:
            EmptyView()
        case .workoutHistory, .observations:
            EmptyView()
        }
    }

    var readinessCard: some View {
        card(title: String(localized: "Readiness"), subtitle: String(localized: "Optional check-in for your coach"), tint: .orange) {
            Button {
                readinessPresented = true
            } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: todayReadiness == nil ? "heart.text.square" : "checkmark.circle.fill")
                        .cadenceFont(.title)
                        .foregroundStyle(todayReadiness == nil ? CadenceTheme.warning : CadenceTheme.success)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(todayReadiness == nil ? "How are you feeling?" : "Today's readiness")
                            .cadenceFont(.bodySemibold)
                        Text(todayReadiness.map { ReadinessCheckInPresenter.summary(for: $0) }
                             ?? "Optional context for the coach")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(CadenceTheme.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("progress.readiness")
        }
    }

    @ViewBuilder
    func card<Content: View>(title: String, subtitle: String? = nil,
                             citation: Citation? = nil, compact: Bool = false,
                             tint: Color? = nil, equalHeight: Bool = false,
                             @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(title).cadenceFont(.bodySemibold)
            if let subtitle {
                Text(subtitle).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            }
            content()
            if let citation {
                Divider().padding(.top, 8)
                CitationLink(citation: citation, compact: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: equalHeight ? .infinity : nil, alignment: .leading)
        .cadenceCard()
    }

    func emptyNote(_ text: String) -> some View {
        Text(text).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder var strengthCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let preparedStrengthData {
                ProgressStrengthChartView(data: preparedStrengthData,
                                          unit: settings.unit,
                                          selectedNames: $selectedStrengthNames,
                                          onAddLift: addLift)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 110)
                    .accessibilityLabel("Preparing lifts chart")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }

    func addLift(_ name: String) {
        addLiftPlan = EditablePlan(
            title: String(localized: "\(name) plan"),
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [EditableExercise(name: name,
                                         sets: [EditableSet(targetReps: 5, targetWeight: nil)],
                                         notes: "")])
    }

    func startAddedPlan(_ plan: EditablePlan) {
        guard active.strengthSession == nil else {
            addLiftPlan = nil
            return
        }
        do {
            let session = try WorkoutRepository.startSession(
                from: plan.unifiedSession(),
                athlete: AthleteExecutionSnapshot(),
                exerciseNameByKey: Dictionary(plan.exercises.map {
                    (ExerciseLibrary.template(matching: $0.name)?.sourceExerciseID
                        ?? ExerciseLibrary.lookupKey($0.name), $0.name)
                }, uniquingKeysWith: { first, _ in first }),
                in: modelContext)
            plan.apply(to: session)
            // Heart rate already connected on the plan page belongs to this workout.
            if let id = model.watchPreflightReservation?.phoneWorkoutSessionID { session.id = id }
            try modelContext.save()
            addLiftPlan = nil
            if active.startStrength(session) {
                model.adoptWatchPreflight(into: session)
                let heartRate = HeartRateSources.start(nil, model: model, settings: settings, context: modelContext)
                StrengthIntensityEstimate.set(heartRate.estimate, for: session.id)
            }
        } catch {
            addLiftPlan = nil
        }
    }

    @ViewBuilder var intensityCard: some View {
        card(title: String(localized: "Load intensity"),
             subtitle: String(localized: "vs. your goal \u{2014} \(settings.trainingGoal.displayName.lowercased())"),
             citation: CitationRegistry.schoenfeld2021, tint: .blue) {
            if let i = facts?.intensity, i.sampleCount > 0 {
                GeometryReader { geo in
                    let w = geo.size.width
                    HStack(spacing: 0) {
                        Rectangle().fill(Color.blue.opacity(0.25)).frame(width: w * CGFloat(i.heavy))
                        Rectangle().fill(Color.green.opacity(0.25)).frame(width: w * CGFloat(i.moderate))
                        Rectangle().fill(Color.gray.opacity(0.20)).frame(width: w * CGFloat(i.light))
                    }
                }
                .frame(height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)
                HStack {
                    Text("heavy \(pct(i.heavy))").foregroundStyle(CadenceTheme.partner)
                    Spacer(); Text("moderate \(pct(i.moderate))").foregroundStyle(CadenceTheme.positiveText)
                    Spacer(); Text("light \(pct(i.light))").foregroundStyle(CadenceTheme.textSecondary)
                }
                .cadenceFont(.caption).padding(.top, 5)
                Text(ProgressPresenter.intensityRead(i, goal: settings.trainingGoal))
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary).padding(.top, 8)
            } else {
                emptyNote(String(localized: "Log the weight on your sets and we'll show how your work splits across heavy, moderate, and light loads \u{2014} and whether that matches your goal's rep range."))
            }
        }
    }

    func pct(_ f: Double) -> String { "\(Int((f * 100).rounded()))%" }

    @ViewBuilder var effortCard: some View {
        card(title: String(localized: "Effort"), citation: CitationRegistry.rpeAutoregulation, compact: true, tint: .orange, equalHeight: true) {
            if let rir = facts?.avgRIR {
                HStack(spacing: 0) {
                    Text(String(format: "%.1f", rir)).cadenceFont(.title)
                    Text(" RIR").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
                Text(ProgressPresenter.effortRead(rir, goal: settings.trainingGoal))
                    .cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary).padding(.top, 3)
            } else {
                emptyNote(String(localized: "Log RPE on your sets to track how close to failure you train."))
            }
        }
        .accessibilityIdentifier("progress.effortCard")
    }
}
