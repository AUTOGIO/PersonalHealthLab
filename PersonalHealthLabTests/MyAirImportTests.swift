import Foundation
import Testing
@testable import PersonalHealthLab

/// Synthetic numbers only.
@MainActor struct MyAirImportTests {
    private let today = Calendar(identifier:.gregorian).date(from:DateComponents(year:2001,month:3,day:20))!
    private func screen(_ date:String) -> [String] {
        ["9:41","my sleep night",date,"myAir score","50","100 points",") 04:10 usage hours  42170","*Q Adjust mask seal  12/20",
         "(1) 2.5 events per hour  4/5","30 6 mask on/off  015","• Total myAir score  58 /100","Therapy statistics-","• Pressure  7,5 cmH20","Dashboard  Sleep  More"]
    }
    private func draft(_ date:String,_ usage:String = "04:10") -> NightDraft {
        var row = MyAirReader.parse(screen(""),page:0,today:today)
        row.date = date
        row.fields[0] = usage
        row.checked = true
        return row
    }
    private func file() -> URL { URL.temporaryDirectory.appending(path:UUID().uuidString + ".json") }

    @Test func readsNumbersDespiteMisreadSlashes() {
        let row = MyAirReader.parse(screen("Monday, March 19 •"),page:0,today:today)
        #expect(row.values == [250,2.5,7.5,6,42,12,4,0,58])
        #expect(row.date == "2001-03-19")
        #expect(row.seal == "Adjust")
        #expect(row.problem == nil && row.sumWarning == nil && !row.checked)
    }
    @Test(arguments:["20 march 2001","","Tuesday, March 19","Wednesday, March 21","Monday, February 30"])
    func uncertainDatesStayBlank(_ text:String) {
        let row = MyAirReader.parse(screen(text),page:0,today:today)
        #expect(row.date.isEmpty && row.problem != nil)
    }
    @Test func lastYearIsUsedWhenThisYearIsStillAhead() {
        #expect(MyAirReader.night(["Sunday, December 31"],today:today) == "2000-12-31")
    }
    @Test func rejectsBadInputAndFlagsWrongSums() {
        var row = draft("2001-03-19")
        #expect(row.problem == nil)
        row.fields[5] = "11"
        #expect(row.sumWarning != nil)
        row.fields[5] = "21"
        #expect(row.problem != nil)
        row.fields[5] = ""
        #expect(row.values == nil)
        #expect(MyAirReader.parse(["A holiday photo"],page:0).problem != nil)
        #expect(NightDraft.day("2001-02-30") == nil && NightDraft.day("2999-01-01") == nil)
    }
    @Test func savesSortedAndBlocksRepeats() throws {
        let url = file()
        defer { try? FileManager.default.removeItem(at:url) }
        #expect(throws:StudyNight.Failure.self) { try StudyNight.save([],to:url) }
        try StudyNight.save([draft("2001-03-19"),draft("2001-03-18","04:20")],to:url)
        let nights = try #require(StudyNight.decode(Data(contentsOf:url)))
        #expect(nights.map(\.day) == ["2001-03-18","2001-03-19"])
        #expect(nights.map(\.recorded) == [true,true])
        #expect(nights[1].values == [250,2.5,7.5,6,42,12,4,0,58] && nights[1].seal == "Adjust")
        let before = try Data(contentsOf:url)
        // Same day with other values, same values on another day, and one good night beside a repeat.
        for batch in [[draft("2001-03-19","05:00")],[draft("2001-03-10")],[draft("2001-03-11","05:01"),draft("2001-03-12","05:01")]] {
            #expect(throws:StudyNight.Failure.self) { try StudyNight.save(batch,to:url) }
        }
        let after = try Data(contentsOf:url)
        #expect(after == before)
    }
    @Test func keepsExistingRowsAndReplacesOnlyGeneratedNights() throws {
        let url = file()
        defer { try? FileManager.default.removeItem(at:url) }
        let row = #""values":[240,2.1,8.3,2,40,15,4,4,63]"#
        try Data("[{\"day\":\"2001-01-01\",\"anchor\":\"2001-01-01\",\"note\":\"kept\",\(row)},{\"day\":\"2001-01-02\",\"anchor\":\"2001-01-01\",\(row)},{\"day\":\"2001-01-03\",\"anchor\":\"2001-01-01\",\(row)}]".utf8).write(to:url)
        try StudyNight.save([draft("2001-01-02")],to:url)
        var nights = try #require(StudyNight.decode(Data(contentsOf:url)))
        #expect(nights.map(\.recorded) == [true,true,false])
        #expect(nights[0].values == [240,2.1,8.3,2,40,15,4,4,63] && nights[0].seal == nil)
        let text = try String(contentsOf:url,encoding:.utf8)
        #expect(text.contains("kept"))
        try StudyNight.delete("2001-01-01",from:url)
        nights = try #require(StudyNight.decode(Data(contentsOf:url)))
        #expect(nights.map(\.day) == ["2001-01-02"])
    }
    @Test func missingSealNeverBecomesAnAssessment() {
        let row = [240.0,2,8,2,40,15,4,4,63]
        for missing: String? in [nil,"","  \n"] {
            let night = StudyNight(day:"2001-01-01",anchor:"2001-01-01",values:row,seal:missing)
            #expect(night.sealDisplay == "Unknown (not recorded)")
        }
        let recorded = StudyNight(day:"2001-01-01",anchor:"2001-01-01",values:row,seal:" Adjust ")
        #expect(recorded.sealDisplay == "Adjust")
    }

    @Test func rangeUsesCalendarDaysInsteadOfRowCount() {
        let nights = ["2001-01-01","2001-02-01","2001-02-02","2001-02-25","2001-02-26","2001-03-04"].map {
            StudyNight(day:$0,anchor:$0,values:[240,2,8,2,40,15,4,4,63])
        }
        #expect(StudyNight.inRange(nights,days:7).map(\.day) == ["2001-02-26","2001-03-04"])
        #expect(StudyNight.inRange(nights,days:30).map(\.day) == ["2001-02-25","2001-02-26","2001-03-04"])
        #expect(StudyNight.inRange(Array(nights.reversed()),days:nil).map(\.day) == nights.map(\.day))
        #expect(StudyNight.inRange([],days:7).isEmpty)
    }

    @Test func unreadableFileIsNeverOverwritten() throws {
        let url = file()
        defer { try? FileManager.default.removeItem(at:url) }
        try Data("not json".utf8).write(to:url)
        #expect(throws:StudyNight.Failure.self) { try StudyNight.save([draft("2001-03-19")],to:url) }
        let text = try String(contentsOf:url,encoding:.utf8)
        #expect(text == "not json")
    }
}
