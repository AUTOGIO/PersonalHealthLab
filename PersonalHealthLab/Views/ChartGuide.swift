import SwiftUI

enum PlotTheme: String, CaseIterable {
    case ocean = "Ocean", yellow = "Yellow", red = "Red", piano = "Piano Black", green = "Green"

    var rgb: SIMD3<Float> {
        switch self {
        case .ocean: [0.01,0.83,0.80]
        case .yellow: [1,0.86,0.18]
        case .red: [1,0.36,0.4]
        case .piano: [0.88,0.9,0.96]
        case .green: [0.26,0.94,0.42]
        }
    }
    var ink: Color { Color(red:Double(rgb.x),green:Double(rgb.y),blue:Double(rgb.z)) }
}

struct ChartGuide: View {
    @AppStorage("showChartGuide") private var visible = true
    let message: String
    init(_ message: String) { self.message = message }
    var body: some View {
        if visible {
            Label(message, systemImage:"info.circle")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
                .frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    static func metric(_ name:String, unit:String? = nil) -> String {
        let meaning = [
            "HRV":"Variation in heartbeat intervals (SDNN)", "Pulse":"Heartbeats per minute",
            "Resting HR":"Heart rate at rest", "Sleep":"Time asleep by wake day",
            "Core":"Time in core sleep", "Deep":"Time in deep sleep", "REM":"Time in REM sleep",
            "Respiration":"Breaths per minute", "SpO₂":"Blood oxygen saturation",
            "Disturbances":"Estimated sleep breathing disturbances per hour • separate from AHI", "Exercise":"Total exercise minutes",
            "Power":"Recorded power output", "VO₂ max":"Estimated maximum oxygen uptake per kilogram",
            "Body mass":"Body weight", "Systolic":"Upper blood pressure reading",
            "Diastolic":"Lower blood pressure reading", "AHI":"Breathing events per hour",
            "Usage":"Device use time", "Pressure":"Device pressure", "Leak":"Air leakage rate"
        ][name] ?? name
        return meaning + " · " + (unit ?? HealthSnapshot.units[name] ?? "") + " by day. Drag to inspect."
    }
}
