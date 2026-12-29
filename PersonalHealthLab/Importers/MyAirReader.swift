// Layer: Importers — reads one myAir night summary from recognized text. Every value stays a draft until the user reviews it.

import Foundation

nonisolated struct NightDraft: Identifiable, Sendable {
    /// Same order as `StudyNight.values`.
    static let labels = ["Usage hh:mm","Events/h","Pressure cmH₂O","Mask on/off","Usage /70","Seal /20","Events /5","Mask /5","myAir /100"]
    /// Largest number each field can hold on the myAir screen. Nil means the screen shows no maximum.
    static let limits: [Double?] = [1440,nil,nil,nil,70,20,5,5,100]
    let id = UUID()
    let page: Int
    /// yyyy-MM-dd. Blank unless myAir's own date was readable.
    var date = ""
    var fields = [String](repeating:"",count:9)
    /// Word myAir shows beside "mask seal".
    var seal = ""
    var checked = false

    static func day(_ text:String, today:Date = .now) -> String? {
        let day = text.trimmingCharacters(in:.whitespaces)
        guard day.range(of:#"^\d{4}-\d{2}-\d{2}$"#,options:.regularExpression) != nil else { return nil }
        let parts = day.split(separator:"-").compactMap { Int($0) }
        let calendar = Calendar(identifier:.gregorian)
        guard parts.count == 3, parts[0] >= 2000,
              let date = calendar.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2])),
              LocalDay.key(date) == day, date <= today else { return nil }
        return day
    }
    var day: String? { Self.day(date) }

    static func number(_ index:Int,_ text:String) -> Double? {
        let text = text.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")
        let value: Double
        if index == 0 {
            guard text.range(of:#"^\d{1,2}:[0-5]\d$"#,options:.regularExpression) != nil else { return nil }
            let parts = text.split(separator:":").compactMap { Double($0) }
            value = parts[0]*60 + parts[1]
        } else {
            let pattern = index == 1 || index == 2 ? #"^\d{1,3}(\.\d+)?$"# : #"^\d{1,3}$"#
            guard text.range(of:pattern,options:.regularExpression) != nil, let parsed = Double(text) else { return nil }
            value = parsed
        }
        if let limit = limits[index], value > limit { return nil }
        return value
    }
    /// All nine values, or nil while any field is missing or malformed.
    var values: [Double]? {
        let parsed = fields.indices.compactMap { Self.number($0,fields[$0]) }
        return parsed.count == Self.labels.count ? parsed : nil
    }
    var problem: String? {
        if day == nil { return "Enter the night's date as YYYY-MM-DD. It cannot be in the future." }
        if let bad = fields.indices.first(where:{ Self.number($0,fields[$0]) == nil }) { return "Check " + Self.labels[bad] + "." }
        return nil
    }
    /// myAir's total is the sum of its four point scores, so a mismatch usually means a misread number.
    var sumWarning: String? {
        guard let values, values[4...7].reduce(0,+) != values[8] else { return nil }
        return "The four point scores do not add up to the total. Compare every number with the picture."
    }
}

nonisolated enum MyAirReader {
    private static func capture(_ pattern:String,_ lines:[String]) -> String? {
        guard let regex = try? NSRegularExpression(pattern:pattern,options:.caseInsensitive) else { return nil }
        for line in lines {
            if let match = regex.firstMatch(in:line,range:NSRange(line.startIndex...,in:line)),
               let range = Range(match.range(at:1),in:line) { return String(line[range]) }
        }
        return nil
    }
    /// myAir prints weekday, month and day without a year. The latest such day is used only when its weekday agrees.
    /// Text typed over the date has no weekday, so it is never taken as the night's date.
    static func night(_ lines:[String], today:Date = .now) -> String {
        let locale = Locale(identifier:"en_US_POSIX")
        var calendar = Calendar(identifier:.gregorian)
        calendar.locale = locale
        let pattern = "\\b((?:" + calendar.weekdaySymbols.joined(separator:"|") + "),?\\s+(?:" + calendar.monthSymbols.joined(separator:"|") + ")\\s+\\d{1,2})\\b"
        guard let text = capture(pattern,lines) else { return "" }
        let parts = text.split(whereSeparator:{ $0 == "," || $0.isWhitespace }).map(String.init)
        guard parts.count == 3, let day = Int(parts[2]),
              let month = calendar.monthSymbols.firstIndex(where:{ $0.caseInsensitiveCompare(parts[1]) == .orderedSame }),
              let weekday = calendar.weekdaySymbols.firstIndex(where:{ $0.caseInsensitiveCompare(parts[0]) == .orderedSame }) else { return "" }
        let thisYear = calendar.component(.year,from:today)
        for year in [thisYear,thisYear-1] {
            let key = String(format:"%04d-%02d-%02d",year,month+1,day)
            guard NightDraft.day(key,today:today) != nil,
                  let date = calendar.date(from:DateComponents(year:year,month:month+1,day:day)) else { continue }
            return calendar.component(.weekday,from:date) == weekday+1 ? key : ""
        }
        return ""
    }
    static func parse(_ lines:[String], page:Int, today:Date = .now) -> NightDraft {
        // Vision often reads the thin slash in "67 / 70" as a 1, so either is accepted before the known maximum.
        func points(_ label:String,_ maximum:Int) -> String {
            capture(label + "\\D*?(\\d{1,3}?)\\s*[/1]\\s*\(maximum)\\s*$",lines) ?? ""
        }
        var draft = NightDraft(page:page)
        draft.date = night(lines,today:today)
        draft.fields = [
            capture(#"(\d{1,2}:\d{2})\s*usage hour"#,lines) ?? "",
            capture(#"(?<![\d.,])(\d{1,3}(?:[.,]\d+)?)\s*events per hour"#,lines) ?? "",
            capture(#"pressure\s+(\d{1,2}(?:[.,]\d+)?)\s*cm"#,lines) ?? "",
            capture(#"(?<!\d)(\d{1,3})\s*mask on"#,lines) ?? "",
            points("usage hour",70), points("mask seal",20), points("events per hour",5),
            points("mask on/off",5), points("total myair score",100),
        ]
        draft.seal = capture(#"(\p{L}+)\s+mask seal"#,lines) ?? ""
        return draft
    }
}
