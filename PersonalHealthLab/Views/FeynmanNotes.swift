import Foundation

/// Plain-language pictures for chart explanations. Descriptive only.
nonisolated enum FeynmanNotes {
    enum Kind {
        case correlation, landscape, pairs, terrain, hourly, ecg, lab
    }

    static func metric(_ name: String) -> String {
        notes[name] ?? generic
    }

    static func chart(_ kind: Kind) -> String {
        switch kind {
        case .correlation:
            "Suppose you lay the shared days out as dots, one measurement across and the other up. Pearson r says how straight that cloud is, from −1 to 1. Spearman ρ asks only whether the order agrees. A strong r means the recorded pairs lined up. It does not mean one pushed the other."
        case .landscape:
            "Suppose the shared days are beads in a box. Left to right is the first measurement, front to back is the second, and height is the third. The mesh is a smoothed guess between the beads, and past them. White squares are the days that were actually recorded. The guess is not another measurement."
        case .pairs:
            "Each dot is one day that had all three readings. The chart puts two of them on the axes and paints the third as color. Nothing is drawn between the dots. A line, when you turn it on, is the straight fit through the dots you see, not a forecast."
        case .terrain:
            "Imagine each pair of metrics as a peg on a board, and the height of the peg as how straight their shared days lined up. The diagonal is a metric compared with itself, so those pegs stand at the top. The cloth hung between pegs is a picture, not a measured pairing."
        case .hourly:
            "Picture a day as a column of hours, midnight at the top. Each cell is the mean pulse the source recorded in that hour, painted from cool to warm. The stripe underneath is the sleep stage that lasted longest in that hour. A blank cell is an hour with no sample, not a pulse of zero."
        case .ecg:
            "The trace is voltage against time, 512 samples in each second. Height is how far the electrical signal sat from the baseline the file recorded, in microvolts. The stacked strips cut that trace into one-second pieces so you can look at their shape. The pieces are not lined up on heartbeats, and the drawing does not name a rhythm."
        case .lab:
            "Each dot is one result someone saved, on the day it was collected. Height is the number written down, in the unit beside it. A line only joins visits that exist. It does not fill a day that has no result."
        }
    }

    static func metricID(_ id: String) -> String {
        let name = [
            "heartRate": "Pulse",
            "restingHeartRate": "Resting HR",
            "heartRateVariabilitySDNN": "HRV",
            "respiratoryRate": "Respiration",
            "oxygenSaturation": "SpO₂",
            "sleepAnalysis": "Sleep",
            "vo2Max": "VO₂ max",
            "appleSleepingBreathingDisturbances": "Disturbances",
            "appleSleepingWristTemperature": "Wrist temperature",
            "usage": "Usage",
            "maskSeal": "Mask seal",
            "eventsPerHour": "AHI",
            "maskOnOff": "Mask on/off",
            "pressure": "Pressure",
            "myAirScore": "Therapy score",
            "bodyMass": "Body mass",
            "bloodPressureSystolic": "Systolic",
            "bloodPressureDiastolic": "Diastolic",
            "appleExerciseTime": "Exercise",
            "runningPower": "Power"
        ][id]
        return metric(name ?? id)
    }

    private static let generic = "Each mark is one day the recorder actually wrote down. The height is that day's number, in the unit on the axis. A gap is a day with no record, not a zero. The line between days is only the pen moving from one record to the next. It does not invent the missing days."

    private static let notes = [
        "HRV": "HRV on this chart is how uneven the gaps between heartbeats were. The source reports that unevenness as SDNN, in milliseconds. Picture a metronome that does not quite keep time. A larger number means the recorded gaps wandered more during the window the watch used. The chart does not turn that number into a stress label.",
        "Pulse": "Pulse is how many times the heart beat in a minute, as the source wrote it down. Each mark is one day's recorded rate. A higher mark means more beats were counted in that sample. The chart does not say what the count ought to be.",
        "Resting HR": "Resting heart rate is the beats per minute the source chose to call resting. This app does not pick those beats again. A mark is one day's reported figure. Set it beside the same person's other days. The picture does not decide which day was calm.",
        "Sleep": "Sleep on this chart is a clock, not a grade. The source marked intervals it called asleep, this app folded the overlaps onto the day you woke, and the height is how many hours that added up to. A taller mark is a longer recorded night. It does not say the night was good or enough.",
        "Core": "Core is the time the source labeled core sleep, added up for the wake day. The height is hours of that label, after overlapping intervals are folded together. A taller mark means more time carried that label. It is the source's category, not a score.",
        "Deep": "Deep is the time the source labeled deep sleep, added up for the wake day. The height is hours of that label, after overlapping intervals are folded together. A taller mark means more time carried that label. It is the source's category, not a score.",
        "REM": "REM is the time the source labeled REM sleep, added up for the wake day. The height is hours of that label, after overlapping intervals are folded together. A taller mark means more time carried that label. It is the source's category, not a score.",
        "Respiration": "Respiration is breaths per minute, as the source counted them, often while you were still. Each mark is one recorded rate. A higher mark means more breaths were counted in that window. The chart does not say how the breathing felt.",
        "SpO₂": "SpO₂ is the oxygen saturation the source's sensor reported, as a percent. Picture a clip or a wrist light estimating how much of the blood's hemoglobin was carrying oxygen. Each mark is one of those reports. A wrist number can differ from a fingertip meter. This chart stores the report and does not grade it.",
        "Disturbances": "Disturbances are the source's estimate of breathing interruptions per hour of sleep. Each mark is that nightly estimate. It is kept apart from the therapy device's events-per-hour figure. The chart does not sort the nights into kinds.",
        "Exercise": "Exercise is minutes the source counted as exercise, added up for the day. A taller mark is a longer total. The source decides which movement goes into the pile. The chart shows the pile and does not rank the day.",
        "Power": "Power is the source's estimate of output during a run, in watts. Picture the device guessing how hard the legs were pushing. Each mark is one of those estimates, not a force measured on a lab bike. The chart keeps the number as reported.",
        "VO₂ max": "VO₂ max here is the source's estimate of how much oxygen the body used per minute, scaled by body mass. It is not a laboratory treadmill test. Each mark is one estimate the export contained. A higher mark means the source wrote a larger estimate.",
        "Body mass": "Body mass is what the scale, the app, or a typed entry recorded, in the unit stored with it. Clothing, the scale, and the time of day can move the number. Each mark is one of those weighings. The chart does not say what the body ought to weigh.",
        "Systolic": "Systolic is the higher number of a blood-pressure reading, the pressure while the heart is squeezing, as the cuff recorded it. Each mark is one reading. Cuff, posture, and timing can change it. The chart does not sort readings into categories.",
        "Diastolic": "Diastolic is the lower number of a blood-pressure reading, the pressure while the heart is filling, as the cuff recorded it. Each mark is one reading. The chart keeps the number as written and does not classify it.",
        "AHI": "AHI on this chart is the events-per-hour figure the therapy device reported for the night. It counts events by the device's own rule. Each mark is that night's figure. It is not a sleep-study result, and the chart does not treat it as one.",
        "Usage": "Usage is how long the therapy device says it ran. Each mark is one night's reported time. An empty night was not measured. It is not stored as zero unless the entry said use was zero.",
        "Pressure": "Pressure is the therapy pressure the device showed for the night, in centimetres of water. Picture the push of air the machine reported. Each mark is that night's figure. The chart does not suggest another setting.",
        "Leak": "Leak is the air the device reported escaping, in litres per minute. Each mark is one night's reported rate. A taller mark means the device wrote a larger leak. The chart does not judge the seal.",
        "Wrist temperature": "Sleeping wrist temperature is the night's wrist temperature a supported watch aggregated, in degrees Celsius. Nothing is plotted until an export contains that identifier. A later import can still recognize it. The chart does not compare it with a fever line.",
        "Mask seal": "Mask seal is the seal figure the device app showed for the night, on the app's own scale. Each mark is that figure. The chart does not turn it into a leak judgment.",
        "Mask on/off": "Mask on/off is the device app's count of times the mask came off and went back on during the night. Each mark is that tally. An empty field means the tally was not entered.",
        "Therapy score": "The therapy score is the number shown on the night summary. How that number is produced has not been confirmed. Each mark is the score as displayed. The chart stores it and does not grade it."
    ]
}
