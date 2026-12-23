import Foundation
import Testing
@testable import PersonalHealthLab

struct PairScatterTests {
    @Test func perfectAndReversedRanks() {
        let x = [1.0, 2, 3, 4, 5]
        #expect(PairScatterMath.spearman(x, [2, 4, 6, 8, 10]) == 1)
        #expect(PairScatterMath.spearman(x, [10, 8, 6, 4, 2]) == -1)
    }

    @Test func monotonicIsNotTheLinearCoefficient() {
        let x = [1.0, 2, 3, 4]
        let y = [1.0, 4, 9, 16]
        #expect(PairScatterMath.spearman(x, y) == 1)
        let linear = HealthStatistics.pearson(x, y)
        #expect(linear != nil)
        #expect(linear! < 1)
    }

    @Test func tiedRanksMatchPearsonOfAverageRanks() {
        let rho = PairScatterMath.spearman([1, 2, 2, 4], [1, 2, 3, 4])
        let ranked = HealthStatistics.pearson([1, 2.5, 2.5, 4], [1, 2, 3, 4])
        #expect(rho == ranked)
    }

    @Test func shortSeriesAndFlatSeriesAreNotEnough() {
        #expect(PairScatterMath.spearman([1, 2], [3, 4]) == nil)
        #expect(PairScatterMath.spearman([1, 1, 1], [4, 5, 6]) == nil)
        #expect(PairScatterMath.association([1, 2], [3, 4]).contains("Not enough data"))
        #expect(PairScatterMath.association([1, 1, 1], [4, 5, 6]).contains("Not enough data"))
    }

    @Test func leastSquaresLine() {
        let fit = PairScatterMath.leastSquares([0, 1, 2], [1, 3, 5])
        #expect(fit?.slope == 2)
        #expect(fit?.intercept == 1)
        #expect(PairScatterMath.leastSquares([1, 1, 1], [1, 2, 3]) == nil)
    }

    @Test func reportedAssociationUsesBothCoefficients() {
        let text = PairScatterMath.association([1, 2, 3, 4, 5], [2, 4, 6, 8, 10])
        #expect(text.contains("Pearson r"))
        #expect(text.contains("Spearman"))
        #expect(!text.contains("Not enough data"))
    }

    @Test func readingStaysDescriptive() {
        let days = (0..<4).map { Date(timeIntervalSince1970: Double($0) * 86400) }
        let sleep = Dictionary(uniqueKeysWithValues: days.enumerated().map { ($1, Double($0) + 4) })
        let hrv = Dictionary(uniqueKeysWithValues: days.enumerated().map { ($1, Double($0) + 20) })
        let hr = Dictionary(uniqueKeysWithValues: days.enumerated().map { ($1, 60.0 - Double($0)) })
        let text = PairScatterMath.reading(
            names: ["Sleep", "HRV", "Resting HR"],
            units: ["Sleep": "h", "HRV": "ms", "Resting HR": "bpm"],
            days: days,
            series: [sleep, hrv, hr]
        )
        #expect(text.contains("matched day"))
        #expect(text.contains("recorded pairs only"))
        #expect(text.contains("does not establish cause"))
        #expect(text.contains("least-squares"))
        #expect(text.contains("Hide sleep < 3 h"))
        #expect(text.contains("n = 4"))
        #expect(text.contains("Pearson r"))
        #expect(!text.localizedCaseInsensitiveContains("diagnos"))
        #expect(!text.localizedCaseInsensitiveContains("normal range"))
    }

    @Test func shortSleepFilterKeepsThreeHours() {
        let days = [0.0, 86400, 172800].map { Date(timeIntervalSince1970: $0) }
        let sleep = [days[0]: 2.9, days[1]: 3.0, days[2]: 3.1]
        #expect(PairScatterMath.excludingShortSleep(days, sleep: sleep) == [days[1], days[2]])
        let missing = [days[0]: 2.9, days[2]: 3.1]
        #expect(PairScatterMath.excludingShortSleep(days, sleep: missing) == [days[2]])
    }
}
