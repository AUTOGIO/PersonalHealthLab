// Read-only, three-axis research snapshot. Health observations are never modified.
import Foundation
import simd

nonisolated struct ResearchCanvasEvidence: Sendable {
    struct Axis:Sendable,Identifiable {
        var id:String { name }
        let name:String
        let unit:String
        let values:[Date:Double]
    }
    struct Pair:Identifiable,Sendable {
        let id:String
        let count:Int
        let coefficient:Double?
    }
    let axes:[Axis]
    let days:[Date]
    let samples:[SIMD3<Float>]
    let windowDays:Int
    let baseline:Double?
    let pairs:[Pair]
    var isDistinct:Bool { Set(axes.map(\.name)).count == 3 }
    var through:Date?
    var from:Date?
    var matched:Int { days.count }

    static func merge(_ snapshot:HealthSnapshot,supplemental:[String:[String:Double]]) -> HealthSnapshot {
        // CPAP CSV and myAir remain separate named series, never merged or imputed.
        var result=snapshot
        var series=result.series
        var units=result.seriesUnits ?? [:]
        for (id,values) in supplemental where !values.isEmpty {
            series[id]=values
            if [StudyReview.csvUsage,StudyReview.myAirUsage].contains(id) { units[id]="h" }
            else if [StudyReview.csvEvents,StudyReview.myAirEvents].contains(id) { units[id]="events/h" }
        }
        result=HealthSnapshot(series:series,ecgs:snapshot.ecgs,
            dayZone:snapshot.dayZone,origins:snapshot.origins,rejectedUnits:snapshot.rejectedUnits,
            hourlyPulse:snapshot.hourlyPulse,sleepStages:snapshot.sleepStages,ecgDetails:snapshot.ecgDetails,seriesUnits:units)
        return result
    }

    static func build(snapshot:HealthSnapshot,scope:StudyScope,timeframe:Timeframe,names:[String]) -> Self {
        let scoped=scope.snapshot(snapshot)
        let wanted=Array(names.prefix(3))
        let allDays=Set(scoped.series.values.flatMap { $0.keys }).compactMap { StudyScope.date($0) }
        let end=allDays.max()
        let first=allDays.min()
        let lower:Date? = {
            guard let end else { return nil }
            var start = scope.lowerBound ?? first ?? end
            if let count=timeframe.dayCount,let floor=Calendar.current.date(byAdding:.day,value:1-count,to:end) { start=max(start,floor) }
            return start
        }()
        let windowDays:Int
        if let lower,let end,lower<=end {
            windowDays=max(0,(Calendar.current.dateComponents([.day],from:lower,to:end).day ?? 0)+1)
        } else { windowDays=0 }
        let axes=wanted.map { name in
            var values=[Date:Double]()
            for (day,value) in scoped.series[name] ?? [:] where value.isFinite {
                guard let date=StudyScope.date(day),let lower,let end,date>=lower,date<=end else {continue}
                values[date]=value
            }
            return Axis(name:name,unit:scoped.unit(for:name),values:values)
        }
        guard axes.count==3,Set(wanted).count==3 else {
            return Self(axes:axes,days:[],samples:[],windowDays:windowDays,baseline:nil,pairs:[],through:end,from:lower)
        }
        let matched=Set(axes[0].values.keys).intersection(axes[1].values.keys).intersection(axes[2].values.keys).sorted()
        // Reject values not representable by the renderer instead of generating a point.
        let days=matched.filter { day in axes.allSatisfy { Float($0.values[day]!).isFinite } }
        let samples=days.map { day in SIMD3<Float>(Float(axes[0].values[day]!),Float(axes[1].values[day]!),Float(axes[2].values[day]!)) }
        var prior=[Date:Double]()
        for (key,value) in scoped.series[wanted[2]] ?? [:] where value.isFinite {
            if let date=StudyScope.date(key) { prior[date]=value }
        }
        let base=days.last.flatMap { HealthStatistics.baseline(prior,before:$0) }.flatMap { $0.count>=7 ? $0.mean : nil }
        let pairs=[(0,1),(0,2),(1,2)].map { a,b in
            let x=Dictionary(uniqueKeysWithValues:days.map {($0,axes[a].values[$0]!)}),y=Dictionary(uniqueKeysWithValues:days.map {($0,axes[b].values[$0]!)})
            let r=HealthStatistics.pearson(x,y)
            return Pair(id:axes[a].name+" × "+axes[b].name,count:r.sharedDays,coefficient:r.sharedDays>=14 ? r.r : nil)
        }
        return Self(axes:axes,days:days,samples:samples,windowDays:windowDays,baseline:base,pairs:pairs,through:end,from:lower)
    }
}
