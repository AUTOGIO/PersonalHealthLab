import Foundation

nonisolated enum ReviewMath {
    // Emit disjoint half-open intervals. Two specific, incompatible stages remain unresolved.
    static func stages(_ rows: [StoreSnapshot.Sample]) -> [StoreSnapshot.Sample] {
        let sorted = rows.sorted { $0.start < $1.start }
        let edges = Set(sorted.flatMap { [$0.start,$0.end] }).sorted()
        var active = [StoreSnapshot.Sample]()
        var result = [StoreSnapshot.Sample]()
        var i = 0
        for (a,b) in zip(edges,edges.dropFirst()) {
            while i < sorted.count && sorted[i].start <= a {
                active.append(sorted[i])
                i += 1
            }
            active.removeAll { $0.end <= a }
            guard var segment = active.first else { continue }
            let prefix = StoreSnapshot.asleepPrefix
            let specific = Set(active.map { String(($0.category ?? "").dropFirst(prefix.count)) }).subtracting(["","Unspecified"])
            let name = specific.count > 1 ? "Conflict" : specific.first ?? "Unspecified"
            let contributors = active.filter { specific.count != 1 || $0.category == prefix + name }
            segment.source = Set(contributors.map { MetricOrigin.label($0.source,$0.device) }).sorted().joined(separator:", ")
            segment.device = ""
            segment.start = a
            segment.end = b
            segment.category = prefix + name
            result.append(segment)
        }
        return result
    }

    static func interval(_ r: Double?, n: Int) -> ClosedRange<Double>? {
        guard let r, n > 3, abs(r) < 1 else { return nil }
        let width = 1.959964 / sqrt(Double(n - 3))
        return tanh(atanh(r)-width)...tanh(atanh(r)+width)
    }

    static func rolling(_ values:[Date:Double], calendar:Calendar = .current) -> [Date:Double] {
        var out = [Date:Double]()
        for day in values.keys {
            let week = (0..<7).compactMap { calendar.date(byAdding:.day,value: -$0,to:day) }.compactMap { values[$0] }
            if week.count == 7 { out[day] = week.reduce(0,+)/7 }
        }
        return out
    }

    static func pairs(_ a:[Date:Double], _ b:[Date:Double], lag:Int, calendar:Calendar = .current) -> [(Date,Double,Double)] {
        a.keys.sorted().compactMap { day in
            guard let next = calendar.date(byAdding:.day,value:lag,to:day), let y = b[next], let x = a[day] else { return nil }
            return (day,x,y)
        }
    }

    // Exploratory alignment, using absolute local excursions relative to a moving baseline.
    static func peaks(_ samples:[Double]) -> [Int] {
        guard samples.count > 256 else { return [] }
        var sum = [0.0]
        for v in samples { sum.append(sum.last! + v) }
        let strength = samples.indices.map { i -> Double in
            let a = max(0,i-60), b = min(samples.count,i+61)
            return abs(samples[i] - (sum[b]-sum[a])/Double(b-a))
        }
        let threshold = strength.sorted()[strength.count*95/100]
        var indices = [Int]()
        for i in 128..<(samples.count-128) where strength[i] > threshold && strength[i] >= strength[i-1] && strength[i] > strength[i+1] {
            if let last = indices.last, i-last < 150 {
                if strength[i] > strength[last] { indices[indices.count-1] = i }
            } else { indices.append(i) }
        }
        return indices
    }
}
