import Foundation
import Testing
@testable import PersonalHealthLab

@MainActor struct GraphReadingTests {
    @Test func emptyAndZeroAreDifferent() {
        let day = Date(timeIntervalSince1970:0)
        #expect(GraphReading.stats([], "h").contains("No observations"))
        #expect(GraphReading.daily("Sleep",[day:0],day).contains("0 h"))
        #expect(GraphReading.daily("Sleep",[:],day).contains("no value"))
        #expect(GraphReading.stats([1,3,.nan],"ms").contains("mean 2 ms"))
    }

    @Test func sharedDatesOnly() {
        let a = Date(timeIntervalSince1970:0)
        let b = a.addingTimeInterval(86400)
        let axes = ["Sleep","HRV","Pulse"]
        let maps = [[a:5.0,b:999.0],[a:22.0],[a:60.0]]
        let text = GraphReading.surface(axes,[a],maps)
        #expect(!text.contains("999"))
        #expect(text.contains("5 h"))
        #expect(text.contains("22 ms"))
        #expect(text.contains("60 bpm"))
        #expect(text.contains("Only points"))
        #expect(GraphReading.surface(axes,[],maps).contains("No shared dates"))
    }

    @Test func associationAndAvailability() {
        #expect(GraphReading.correlation(nil,2).contains("at least three"))
        #expect(GraphReading.correlation(-0.5,10).contains("lower Y"))
        #expect(GraphReading.correlation(0,10).contains("No linear association"))
        #expect(GraphReading.correlation(0.5,10).contains("higher Y"))
    }

    @Test func plainWordsFollowTheNumbers() {
        let day = Date(timeIntervalSince1970:0)
        let sleep = GraphReading.daily("Sleep",[day:0],day)
        #expect(sleep.contains("0 h"))
        #expect(sleep.contains("clock, not a grade"))
        let axes = ["Sleep","HRV","Pulse"]
        let maps = [[day:5.0],[day:22.0],[day:60.0]]
        let surface = GraphReading.surface(axes,[day],maps)
        #expect(surface.contains("Only points"))
        #expect(surface.contains("smoothed guess"))
        let correlation = GraphReading.correlation(nil,2)
        #expect(correlation.contains("at least three"))
        #expect(correlation.contains("Suppose you lay"))
        let unknown = GraphReading.daily("Glucose",[day:1],day)
        #expect(unknown.contains("not a zero"))
        for note in [FeynmanNotes.metric("Sleep"), FeynmanNotes.metric("HRV"), FeynmanNotes.chart(.correlation), FeynmanNotes.chart(.landscape)] {
            let lower = note.lowercased()
            #expect(!lower.contains("diagnos"))
            #expect(!lower.contains("treatment"))
            #expect(!lower.contains("normal range"))
            #expect(!lower.contains("you should"))
        }
    }
}
