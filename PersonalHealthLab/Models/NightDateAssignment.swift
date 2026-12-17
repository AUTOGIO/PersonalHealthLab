// Layer: Models — which calendar day a night belongs to.

import Foundation

nonisolated enum NightDateAssignment {
    /// The night belongs to the Gregorian calendar day of its end instant, in `timeZone`.
    /// A session that starts in the evening and ends the next morning belongs to that morning.
    /// If `end` is nil, the start instant is used instead.
    /// The result is midnight at the start of that calendar day in `timeZone`.
    /// Synthetic fixtures pass UTC. A later import passes the offset stored on the record.
    static func nightDate(start: Date, end: Date?, timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let instant = end ?? start
        let parts = calendar.dateComponents([.year, .month, .day], from: instant)
        return calendar.date(from: DateComponents(
            timeZone: timeZone,
            year: parts.year,
            month: parts.month,
            day: parts.day
        ))!
    }
}
