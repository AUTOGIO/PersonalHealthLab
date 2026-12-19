import Foundation

nonisolated enum ReviewText {
    static let storageKey = "review-text-v1"
    static func note(_ day:Date) -> String { "note-" + LocalDay.key(day) }
    static func interval(_ analyte:String,_ unit:String,_ date:Date) -> String {
        "range|\(analyte)|\(unit)|\(date.timeIntervalSince1970)"
    }
    static func read(_ data:Data) -> [String:String] {
        (try? JSONDecoder().decode([String:String].self,from:data)) ?? [:]
    }
    static func updated(_ data:Data,key:String,text:String) throws -> Data {
        var rows = data.isEmpty ? [:] : try JSONDecoder().decode([String:String].self,from:data)
        rows[key] = text.isEmpty ? nil : text
        return try JSONEncoder().encode(rows)
    }
}
