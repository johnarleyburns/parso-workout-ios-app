import Testing
import CadenceFeatures
@testable import CadencePhoneFeatures

struct NextUpDockPresenterTests {
    @Test func soloDockNamesTheExerciseAndSet() {
        let p = NextUpDockPresenter.make(
            exerciseName: "Bench Press", setNumber: 3, performerName: nil,
            loadText: "80 kg", reps: 8, action: .logNow(weightKg: 80, reps: 8))
        #expect(p.title == "Bench Press · set 3")
        #expect(p.detail == "80 kg × 8")
        #expect(p.buttonTitle == "Log set")
        #expect(!p.isPartner)
    }

    @Test func partnerDockSaysWhoIsUpAndLogsForThem() {
        let p = NextUpDockPresenter.make(
            exerciseName: "Bench Press", setNumber: 2, performerName: "Sam",
            loadText: "60 kg", reps: 8, action: .logNow(weightKg: 60, reps: 8))
        #expect(p.title == "Sam is up")
        #expect(p.detail == "Bench Press · set 2 · 60 kg × 8")
        #expect(p.buttonTitle == "Log for Sam")
        #expect(p.isPartner)
    }

    @Test func unknownLoadAsksForASetInsteadOfLoggingZero() {
        let p = NextUpDockPresenter.make(
            exerciseName: "Bench Press", setNumber: 1, performerName: "Sam",
            loadText: "—", reps: 8, action: .editFirst)
        #expect(p.buttonTitle == "Enter set")
        #expect(p.detail.contains("— × 8"))
    }

    @Test func partnerSessionNamesTheOwnerToo() {
        let p = NextUpDockPresenter.make(
            exerciseName: "Bench Press", setNumber: 3, performerName: "Me",
            loadText: "80 kg", reps: 8, action: .logNow(weightKg: 80, reps: 8))
        #expect(p.title == "You're up")
        #expect(p.detail == "Bench Press · set 3 · 80 kg × 8")
        #expect(p.buttonTitle == "Log for Me")
        #expect(p.isPartner)
    }

    @Test func restDetailCarriesTheNextLifterAndLoad() {
        #expect(NextUpDockPresenter.restDetail(
            exerciseName: "Bench Press", setNumber: 3, performerName: nil,
            loadText: "80 kg", reps: 8) == "Up next · set 3 · 80 kg × 8 · Bench Press")
        #expect(NextUpDockPresenter.restDetail(
            exerciseName: "Bench Press", setNumber: 2, performerName: "Sam",
            loadText: "60 kg", reps: 8) == "Up next · Sam · set 2 · 60 kg × 8 · Bench Press")
    }
}
