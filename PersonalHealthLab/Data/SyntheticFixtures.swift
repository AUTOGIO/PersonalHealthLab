// SYNTHETIC — not real health data
// Layer: Data — deterministic fixtures for tests and the Overview demo.

import Foundation

nonisolated struct SyntheticTherapyNight: Equatable, Sendable {
    var dataStatus: DataStatus
    var usageMinutes: Double?
    var maskSealScore: Double?
    var eventsPerHour: Double?
    var maskOnOffCount: Int?
    var pressureCmH2O: Double?
    var myAirScore: Double?
}

nonisolated struct SyntheticNight: Equatable, Sendable, Identifiable {
    var index: Int
    var nightDate: Date
    var sleepDurationHours: Double
    var hrvSDNNMilliseconds: Double
    var restingHeartRateBPM: Double
    var oxygenSaturationPercent: Double
    var respiratoryRateBreathsPerMinute: Double
    var therapy: SyntheticTherapyNight

    var id: Int { index }
}

nonisolated struct SyntheticHeartRateSample: Equatable, Sendable, Identifiable {
    var timestamp: Date
    var beatsPerMinute: Double

    var id: Date { timestamp }
}

nonisolated struct SyntheticCatalog: Equatable, Sendable {
    var nights: [SyntheticNight]
    var intradayHeartRate: [SyntheticHeartRateSample]
}

nonisolated enum SyntheticCalendar {
    static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    static let anchor: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
    }()
}

nonisolated enum SyntheticFixtures {
    /// Fixed seed for the Overview demo. Tests pass their own seed.
    static let demoSeed: UInt64 = 0x5048_4C41_4200_0001

    static func catalog(seed: UInt64) -> SyntheticCatalog {
        var generator = SplitMix64(seed: seed)
        let calendar = SyntheticCalendar.utc
        var nights: [SyntheticNight] = []
        nights.reserveCapacity(120)

        let utc = TimeZone(secondsFromGMT: 0)!
        for index in 0..<120 {
            let dayStart = calendar.date(byAdding: .day, value: index, to: SyntheticCalendar.anchor)!
            let sessionStart = calendar.date(byAdding: .hour, value: 22, to: dayStart)!
            let sessionEnd = sessionStart.addingTimeInterval(8.5 * 3_600)
            let nightDate = NightDateAssignment.nightDate(start: sessionStart, end: sessionEnd, timeZone: utc)
            let wave = sin(Double(index) / 9.0)
            let sleep = 6.4 + (wave * 1.2) + ((generator.unitInterval() - 0.5) * 0.6)
            let hrv = 48 + (wave * 16) + ((generator.unitInterval() - 0.5) * 8)
            let resting = 64 + (sin(Double(index) / 14.0) * 6) + ((generator.unitInterval() - 0.5) * 4)
            let spo2 = 96 + (generator.unitInterval() * 2.5)
            let respiratory = 14 + (sin(Double(index) / 11.0) * 2) + ((generator.unitInterval() - 0.5) * 1.5)
            let drawnUsage = generator.unitInterval() * 400 + 40
            let drawnSeal = generator.unitInterval() * 18
            let drawnEvents = generator.unitInterval() * 8
            let drawnOnOff = Int(generator.unitInterval() * 4)
            let drawnPressure = 6 + (generator.unitInterval() * 6)
            let drawnScore = generator.unitInterval() * 90 + 5

            let therapy: SyntheticTherapyNight
            switch index % 10 {
            case 0:
                therapy = SyntheticTherapyNight(
                    dataStatus: .confirmedNoTherapy,
                    usageMinutes: nil,
                    maskSealScore: nil,
                    eventsPerHour: nil,
                    maskOnOffCount: nil,
                    pressureCmH2O: nil,
                    myAirScore: nil
                )
            case 1:
                therapy = SyntheticTherapyNight(
                    dataStatus: .unavailable,
                    usageMinutes: nil,
                    maskSealScore: nil,
                    eventsPerHour: nil,
                    maskOnOffCount: nil,
                    pressureCmH2O: nil,
                    myAirScore: nil
                )
            case 2:
                therapy = SyntheticTherapyNight(
                    dataStatus: .missingRecord,
                    usageMinutes: nil,
                    maskSealScore: nil,
                    eventsPerHour: nil,
                    maskOnOffCount: nil,
                    pressureCmH2O: nil,
                    myAirScore: nil
                )
            case 4:
                therapy = SyntheticTherapyNight(
                    dataStatus: .unverifiedEntry,
                    usageMinutes: drawnUsage,
                    maskSealScore: nil,
                    eventsPerHour: nil,
                    maskOnOffCount: nil,
                    pressureCmH2O: nil,
                    myAirScore: nil
                )
            case 5:
                therapy = SyntheticTherapyNight(
                    dataStatus: .recordedZero,
                    usageMinutes: 0,
                    maskSealScore: nil,
                    eventsPerHour: nil,
                    maskOnOffCount: nil,
                    pressureCmH2O: nil,
                    myAirScore: nil
                )
            case 6:
                therapy = SyntheticTherapyNight(
                    dataStatus: .invalidValue,
                    usageMinutes: nil,
                    maskSealScore: nil,
                    eventsPerHour: nil,
                    maskOnOffCount: nil,
                    pressureCmH2O: nil,
                    myAirScore: nil
                )
            default:
                therapy = SyntheticTherapyNight(
                    dataStatus: index % 10 == 3 ? .unverifiedEntry : .verified,
                    usageMinutes: drawnUsage,
                    maskSealScore: drawnSeal,
                    eventsPerHour: drawnEvents,
                    maskOnOffCount: drawnOnOff,
                    pressureCmH2O: drawnPressure,
                    myAirScore: drawnScore
                )
            }

            nights.append(
                SyntheticNight(
                    index: index,
                    nightDate: nightDate,
                    sleepDurationHours: sleep,
                    hrvSDNNMilliseconds: hrv,
                    restingHeartRateBPM: resting,
                    oxygenSaturationPercent: spo2,
                    respiratoryRateBreathsPerMinute: respiratory,
                    therapy: therapy
                )
            )
        }

        var samples: [SyntheticHeartRateSample] = []
        let sampleCount = 3 * 24 * 4
        samples.reserveCapacity(sampleCount)
        for step in 0..<sampleCount {
            let timestamp = calendar.date(byAdding: .minute, value: step * 15, to: SyntheticCalendar.anchor)!
            let beats = 70 + (18 * sin(Double(step) / 12.0)) + ((generator.unitInterval() - 0.5) * 6)
            samples.append(SyntheticHeartRateSample(timestamp: timestamp, beatsPerMinute: beats))
        }

        return SyntheticCatalog(nights: nights, intradayHeartRate: samples)
    }
}

/// Seeded generator. Same seed and same call order produce the same stream.
nonisolated struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func unitInterval() -> Double {
        let bits = next() >> 11
        return Double(bits) / Double(1 << 53)
    }
}
