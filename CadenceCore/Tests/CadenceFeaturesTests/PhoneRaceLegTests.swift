import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
@testable import CadencePhoneFeatures

struct PhoneRaceLegTests {
    private func recorded(_ type: CardioType, meters: Double?) -> CardioWorkoutSummary {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return CardioWorkoutSummary(id: UUID(), type: type, start: start, end: start.addingTimeInterval(600),
                                    distanceMeters: meters)
    }

    @Test func aPoolSwimIsAsLongAsItsLengthsAndUsesNoGPS() {
        let race = PhoneRaceSetup(kind: .triathlon, poolLengthMeters: 50).race
        let leg = PhoneRaceLeg.finished(recorded(.swim, meters: nil), of: race, poolLengths: 15)
        #expect(leg.distanceMeters == 750)
        #expect(leg.detail?.poolLengthMeters == 50)
        #expect(leg.detail?.multisport == race.reference)
        #expect(!PhoneRaceLeg.usesGPS(.swim, poolLengthMeters: 50))
        #expect(PhoneRaceLeg.usesGPS(.swim, poolLengthMeters: nil))
        #expect(PhoneRaceLeg.usesGPS(.cycle, poolLengthMeters: 50))
    }

    @Test func bikeAndRunKeepTheirMeasuredDistance() {
        var race = PhoneRaceSetup(kind: .brick, poolLengthMeters: 25).race
        #expect(race.poolLengthMeters == nil)
        race.beginLeg(at: Date())
        race.finishLeg(at: Date(), meters: 1)
        let leg = PhoneRaceLeg.finished(recorded(.run, meters: 5_010), of: race, poolLengths: 3)
        #expect(leg.distanceMeters == 5_010)
        #expect(leg.detail?.multisport?.legIndex == 1)
    }
}
