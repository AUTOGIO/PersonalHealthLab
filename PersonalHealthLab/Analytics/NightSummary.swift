// Layer: Analytics — plain sentences about one recorded myAir night and its week. Fixed rules only. It describes the numbers and does not judge or advise.

import Foundation

enum NightSummary {
    /// Fewer nights than this make an average too thin to compare with.
    static let minimumOthers = 3
    private static let parts = [(4,"usage",70),(5,"mask seal",20),(6,"events",5),(7,"mask on/off",5)]

    /// `nights` may include generated nights. They are never counted.
    static func sentences(for night:StudyNight, among nights:[StudyNight]) -> [String] {
        guard night.recorded else { return [] }
        let values = night.values
        let others = nights.filter { $0.recorded && $0.day != night.day }
        return [points(values), measurements(night), comparison(values,others.map(\.values))]
    }

    /// The seven calendar days ending on this night. Days without a recorded night are left out of the averages.
    static func week(endingOn night:StudyNight, among nights:[StudyNight]) -> String? {
        let parts = night.day.split(separator:"-").compactMap { Int($0) }
        let calendar = Calendar(identifier:.gregorian)
        guard night.recorded, parts.count == 3,
              let end = calendar.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2])),
              let start = calendar.date(byAdding:.day,value:-6,to:end) else { return nil }
        let first = LocalDay.key(start)
        // ISO days sort as text.
        let week = nights.filter { $0.recorded && $0.day >= first && $0.day <= night.day }.map(\.values)
        guard week.count > 1 else { return "\(first) to \(night.day): this is the only recorded night, so there is no weekly average." }
        func mean(_ index:Int) -> Double { week.map { $0[index] }.reduce(0,+) / Double(week.count) }
        func one(_ value:Double) -> String { value.formatted(.number.precision(.fractionLength(1))) }
        let losses = Self.parts.map { part in (name:part.1,lost:part.2*week.count-week.map { Int($0[part.0]) }.reduce(0,+)) }
        let most = losses.map(\.lost).max() ?? 0
        let cost = most > 0
            ? "Most points lost: " + losses.filter { $0.lost == most }.map(\.name).joined(separator:" and ") + ", \(most) in total."
            : "No part lost points."
        return "\(first) to \(night.day), \(week.count) of 7 nights recorded: average score \(one(mean(8))), average usage \(duration(Int(mean(0).rounded()))), average events per hour \(one(mean(1))). " + cost
    }

    private static func points(_ values:[Double]) -> String {
        let lost = parts.map { (name:$0.1,lost:$0.2-Int(values[$0.0]),maximum:$0.2) }.filter { $0.lost > 0 }.sorted { $0.lost > $1.lost }
        let start = "This night scored \(Int(values[8])) of 100."
        guard let first = lost.first else { return start + " No part lost points." }
        let rest = lost.dropFirst().map { "\($0.name) lost \($0.lost) of \($0.maximum)" }
        return start + " Points lost, largest first: \(first.name) lost \(first.lost) of \(first.maximum)" + (rest.isEmpty ? "" : ", " + rest.joined(separator:", ")) + "."
    }

    private static func measurements(_ night:StudyNight) -> String {
        "myAir showed \(duration(Int(night.values[0]))) of use, \(night.display(1)) events per hour, a mask on/off count of \(night.display(3)) and a pressure of \(night.display(2)) cmH₂O."
    }

    private static func comparison(_ values:[Double],_ others:[[Double]]) -> String {
        guard others.count >= minimumOthers else {
            return "A comparison appears once this range has at least \(minimumOthers) other recorded nights. It has \(others.count)."
        }
        func change(_ index:Int,_ scale:Double = 1) -> Double {
            let mean = others.map { $0[index] }.reduce(0,+) / Double(others.count)
            return ((values[index]-mean)*scale).rounded()/scale
        }
        func phrase(_ name:String,_ change:Double,_ amount:String,_ more:String = "higher",_ less:String = "lower") -> String {
            change == 0 ? "\(name) about the same" : "\(name) \(amount) \(change > 0 ? more : less)"
        }
        let score = change(8), usage = change(0), events = change(1,10), mask = change(3,10)
        func one(_ value:Double) -> String { abs(value).formatted(.number.precision(.fractionLength(0...1))) }
        return "Against the average of the \(others.count) other recorded nights in this range: " + [
            phrase("score",score,"\(Int(abs(score))) " + (abs(score) == 1 ? "point" : "points")),
            phrase("usage",usage,duration(Int(abs(usage))),"longer","shorter"),
            phrase("events per hour",events,one(events)),
            phrase("mask on/off count",mask,one(mask)),
        ].joined(separator:", ") + "."
    }

    private static func duration(_ minutes:Int) -> String {
        minutes < 60 ? "\(minutes) min" : "\(minutes/60) h \(minutes%60) min"
    }
}
