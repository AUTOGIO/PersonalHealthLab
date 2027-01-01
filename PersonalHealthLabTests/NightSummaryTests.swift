import Testing
@testable import PersonalHealthLab

/// Synthetic numbers only.
@MainActor struct NightSummaryTests {
    private func night(_ day:Int,_ values:[Double],fake:Bool = false) -> StudyNight {
        StudyNight(day:"2001-01-0\(day)",anchor:fake ? "2001-01-01" : "2001-01-0\(day)",values:values)
    }
    private let target:[Double] = [250,2.5,7.5,6,42,12,4,0,58]

    @Test func listsLostPointsLargestFirst() {
        let text = NightSummary.sentences(for:night(1,target),among:[])
        #expect(text[0] == "This night scored 58 of 100. Points lost, largest first: usage lost 28 of 70, mask seal lost 8 of 20, mask on/off lost 5 of 5, events lost 1 of 5.")
        #expect(text[1].contains("4 h 10 min of use"))
        let full = NightSummary.sentences(for:night(1,[430,1,8,1,70,20,5,5,100]),among:[])
        #expect(full[0] == "This night scored 100 of 100. No part lost points.")
    }
    @Test func comparesOnlyWithOtherRecordedNights() {
        let other:[Double] = [320,2,8,6,53,12,4,0,69]
        var nights = [night(1,target),night(2,other),night(3,other)]
        // Generated nights never make up the numbers.
        nights += [night(5,[1,99,1,99,0,0,0,0,0],fake:true),night(6,[1,99,1,99,0,0,0,0,0],fake:true)]
        #expect(NightSummary.sentences(for:nights[0],among:nights)[2] == "A comparison appears once this range has at least 3 other recorded nights. It has 2.")
        nights.append(night(4,other))
        let text = NightSummary.sentences(for:nights[0],among:nights)[2]
        #expect(text.contains("the 3 other recorded nights"))
        #expect(text.contains("score 11 points lower, usage 1 h 10 min shorter"))
        #expect(text.contains("mask on/off count about the same"))
    }
    @Test func weekCoversSevenDaysEndingOnTheNight() throws {
        func dated(_ day:String,_ values:[Double],_ anchor:String? = nil) -> StudyNight { StudyNight(day:day,anchor:anchor ?? day,values:values) }
        let end = dated("2001-03-03",target)
        let nights = [dated("2001-02-24",[1,99,1,99,0,0,0,0,0]), // Eighth day back.
                      dated("2001-02-25",[310,3.5,8,2,51,12,4,3,70]),
                      dated("2001-03-02",[1,99,1,99,0,0,0,0,0],"2001-03-03"), // Generated.
                      end,
                      dated("2001-03-04",[1,99,1,99,0,0,0,0,0])]
        #expect(NightSummary.week(endingOn:end,among:nights) == "2001-02-25 to 2001-03-03, 2 of 7 nights recorded: average score 64.0, average usage 4 h 40 min, average events per hour 3.0. Most points lost: usage, 47 in total.")
        let alone = try #require(NightSummary.week(endingOn:end,among:[end]))
        #expect(alone.contains("only recorded night"))
        #expect(NightSummary.week(endingOn:nights[2],among:nights) == nil)
    }
    @Test func generatedNightsHaveNoSummary() {
        #expect(NightSummary.sentences(for:night(2,target,fake:true),among:[]).isEmpty)
    }
}
