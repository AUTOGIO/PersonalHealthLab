// Layer: Metrics — in-memory metric catalog. Not a SwiftData model and not a diagnosis.

import Foundation

nonisolated enum MetricCategory: String, Sendable, Equatable {
    case heart
    case sleep
    case respiratory
    case oxygen
    case fitness
    case therapy
    case body
}

nonisolated enum MetricValidationStatus: String, Sendable, Equatable {
    case descriptiveOnly
    case unavailableInCurrentExports
}

nonisolated enum ReferenceConfirmation: String, Sendable, Equatable {
    case confirmed
    case unconfirmed
}

nonisolated struct MetricReference: Equatable, Sendable {
    var url: URL
    var confirmation: ReferenceConfirmation
}

nonisolated struct MetricDefinition: Identifiable, Equatable, Sendable {
    var id: String
    var displayName: String
    var category: MetricCategory
    var canonicalUnit: String
    var sources: [String]
    var formula: String?
    var definition: String
    var interpretationGuideline: String
    var limitations: String
    var references: [MetricReference]
    var validationStatus: MetricValidationStatus
    /// Phase 1 compares a person with their own later baseline. Clinical ranges are not set.
    var personalBaselineOnly: Bool
    var clinicalReferenceRange: String?
    var clinicalReferenceRangeNote: String
}

nonisolated struct MetricRegistry: Equatable, Sendable {
    var definitions: [MetricDefinition]

    func definition(id: String) -> MetricDefinition? {
        definitions.first { $0.id == id }
    }

    static let mvp = MetricRegistry(definitions: MetricSeed.all)
}

nonisolated private enum MetricLinks {
    static let heartRate = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartrate")!
    static let restingHeartRate = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/restingheartrate")!
    static let hrv = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilitysdnn")!
    static let respiratoryRate = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/respiratoryrate")!
    static let oxygen = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/oxygensaturation")!
    static let sleep = URL(string: "https://developer.apple.com/documentation/healthkit/hkcategorytypeidentifier/sleepanalysis")!
    static let vo2 = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/vo2max")!
    static let breathing = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/applesleepingbreathingdisturbances")!
    static let wrist = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/applesleepingwristtemperature")!
    static let bodyMass = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/bodymass")!
    static let systolic = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/bloodpressuresystolic")!
    static let diastolic = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/bloodpressurediastolic")!
    static let exercise = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/appleexercisetime")!
    static let runningPower = URL(string: "https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/runningpower")!
    static let airMini = URL(string: "https://www.resmed.com/en-us/products/cpap/machines/airmini/")!
    static let airMiniScore = URL(string: "https://ap.resmed.com/knowledge/how-does-the-airmini-app-calculate-the-therapy-score")!
}

nonisolated private enum MetricSeed {
    static let notSet = "not set"
    static let noCutoff = "No cutoff is applied in this phase."

    static let all: [MetricDefinition] = [
        metric(
            id: "heartRate",
            displayName: "Heart rate",
            category: .heart,
            unit: "count/min",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Heart beats per minute reported by the source for one sample.",
            interpretation: "The series shows how the reported rate changes over time for this person. \(noCutoff)",
            limitations: "Motion, fit, and the source's sample timing can change the reported number. This app stores the number and does not classify it.",
            references: [MetricLinks.heartRate]
        ),
        metric(
            id: "restingHeartRate",
            displayName: "Resting heart rate",
            category: .heart,
            unit: "count/min",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Daily resting heart rate reported by Apple Health, using the source's own definition of resting.",
            interpretation: "Compare one day with the same person's other days. \(noCutoff)",
            limitations: "The source decides which samples count as resting. This app does not replace that rule or add one of its own.",
            references: [MetricLinks.restingHeartRate]
        ),
        metric(
            id: "heartRateVariabilitySDNN",
            displayName: "Heart rate variability (SDNN)",
            category: .heart,
            unit: "ms",
            sources: ["Apple Health"],
            formula: "SDNN reported by the source for the source's own window. Phase 1 does not recompute it.",
            definition: "Standard deviation of inter-beat intervals, in milliseconds, as reported by Apple Health.",
            interpretation: "Use the series to see how the reported SDNN changes for this person. \(noCutoff)",
            limitations: "SDNN depends on the window the source used. A single value is not a stress or illness label.",
            references: [MetricLinks.hrv]
        ),
        metric(
            id: "respiratoryRate",
            displayName: "Respiratory rate",
            category: .respiratory,
            unit: "count/min",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Breaths per minute reported by the source for a sample, often taken during sleep.",
            interpretation: "The series shows the reported rate over time for this person. \(noCutoff)",
            limitations: "The source chooses the window and the sensor path. This app does not relabel the sample.",
            references: [MetricLinks.respiratoryRate]
        ),
        metric(
            id: "oxygenSaturation",
            displayName: "Oxygen saturation",
            category: .oxygen,
            unit: "%",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Oxygen saturation percentage reported by the source pulse oximeter.",
            interpretation: "Read the reported percentage against the same person's other samples. \(noCutoff)",
            limitations: "A wrist reading can differ from a fingertip medical oximeter. This app stores the reported percentage only.",
            references: [MetricLinks.oxygen]
        ),
        metric(
            id: "sleepAnalysis",
            displayName: "Sleep analysis",
            category: .sleep,
            unit: "h",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Apple Health sleep samples, including the source's stage category and the duration of each sample. Duration is stored in hours.",
            interpretation: "Durations and stage labels are shown as reported. \(noCutoff)",
            limitations: "Stage names belong to the source. This app does not score sleep quality.",
            references: [MetricLinks.sleep]
        ),
        metric(
            id: "vo2Max",
            displayName: "VO₂ max",
            category: .fitness,
            unit: "mL/min·kg",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Cardio fitness estimate reported by Apple Health as VO₂ max.",
            interpretation: "The estimate is the source's number for this person. \(noCutoff)",
            limitations: "This is not a laboratory cardiopulmonary test. The export may contain only a few samples.",
            references: [MetricLinks.vo2]
        ),
        metric(
            id: "appleSleepingBreathingDisturbances",
            displayName: "Sleeping breathing disturbances",
            category: .respiratory,
            unit: "count",
            sources: ["Apple Health"],
            formula: nil,
            definition: "The sleeping breathing disturbances quantity Apple Health records for a night. The export's unit label for this identifier is count.",
            interpretation: "The value is kept as reported. \(noCutoff)",
            limitations: "This app does not apply Apple's classification of the quantity. The canonical unit is count.",
            references: [MetricLinks.breathing]
        ),
        metric(
            id: "appleSleepingWristTemperature",
            displayName: "Sleeping wrist temperature",
            category: .sleep,
            unit: "degC",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Absolute wrist temperature aggregated over a night by a supported Apple Watch, in degrees Celsius. Apple Health may also show a difference from the person's own baseline.",
            interpretation: "There is nothing to plot until an export contains this identifier. \(noCutoff)",
            limitations: "The exports reviewed in Phase 0 did not include this identifier, so the entry is marked unavailable. A later import can still recognize it.",
            references: [MetricLinks.wrist],
            validationStatus: .unavailableInCurrentExports
        ),
        metric(
            id: "usage",
            displayName: "Therapy usage",
            category: .therapy,
            unit: "min",
            sources: ["ResMed AirMini"],
            formula: nil,
            definition: "Minutes of therapy use shown for one night in the AirMini app. An empty field means it was not measured. Zero is stored only when the entry says use was zero.",
            interpretation: "Compare reported minutes with the same person's other nights. \(noCutoff)",
            limitations: "A missing night is not stored as zero. Manual entry and later OCR can both be wrong until the user marks the night verified.",
            references: [MetricLinks.airMini, MetricLinks.airMiniScore],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "maskSeal",
            displayName: "Mask seal",
            category: .therapy,
            unit: "score",
            sources: ["ResMed AirMini"],
            formula: nil,
            definition: "Mask-seal figure shown for the night in the AirMini app. The figure uses the app's own scale.",
            interpretation: "The figure is the device app's number for that night. \(noCutoff)",
            limitations: "The app's seal component is not a clinical reference range. This app does not convert it into a leak judgment.",
            references: [MetricLinks.airMini, MetricLinks.airMiniScore],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "eventsPerHour",
            displayName: "Events per hour",
            category: .therapy,
            unit: "count/h",
            sources: ["ResMed AirMini"],
            formula: nil,
            definition: "Device-reported residual events per hour from the AirMini night summary. This is not a clinical diagnostic AHI.",
            interpretation: "The number is the device's residual-event figure for that night. \(noCutoff)",
            limitations: "Firmware, mask leak, and the device's event rules affect the figure. It is not a sleep-study AHI, and this app does not treat it as one.",
            references: [MetricLinks.airMini, MetricLinks.airMiniScore],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "maskOnOff",
            displayName: "Mask on/off count",
            category: .therapy,
            unit: "count",
            sources: ["ResMed AirMini"],
            formula: nil,
            definition: "Count of mask on/off events shown for the night in the AirMini app.",
            interpretation: "The count is the device app's tally for that night. \(noCutoff)",
            limitations: "The tally follows the device's own rule for an on/off event. An empty field means the tally was not entered.",
            references: [MetricLinks.airMini, MetricLinks.airMiniScore],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "pressure",
            displayName: "Therapy pressure",
            category: .therapy,
            unit: "cmH2O",
            sources: ["ResMed AirMini"],
            formula: nil,
            definition: "Therapy pressure shown for the night by the AirMini, in centimetres of water.",
            interpretation: "The value is the pressure figure displayed for that night. \(noCutoff)",
            limitations: "The field is whatever the night summary shows. This app does not recommend a pressure.",
            references: [MetricLinks.airMini],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "myAirScore",
            displayName: "Therapy score",
            category: .therapy,
            unit: "score",
            sources: ["ResMed AirMini"],
            formula: nil,
            definition: "Night score stored under the registry id myAirScore, which is the plan's field name. The score is the number shown on the night summary. Which ResMed app or service produces it has not been confirmed. This app stores the displayed score and does not grade it.",
            interpretation: "The score is the number shown for that night. \(noCutoff)",
            limitations: "How the score is produced has not been confirmed. It is not a clinical scale.",
            references: [MetricLinks.airMini, MetricLinks.airMiniScore],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "bodyMass",
            displayName: "Body mass",
            category: .body,
            unit: "kg",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Body mass recorded in Apple Health by a scale, an app, or manual entry.",
            interpretation: "Compare one reading with the same person's other readings. \(noCutoff)",
            limitations: "Scales, clothing, and time of day change the recorded number. This app keeps the unit as written.",
            references: [MetricLinks.bodyMass],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "bloodPressureSystolic",
            displayName: "Systolic blood pressure",
            category: .heart,
            unit: "mmHg",
            sources: ["Apple Health"],
            formula: nil,
            definition: "The systolic number of a blood pressure reading recorded in Apple Health.",
            interpretation: "The value is kept as reported. \(noCutoff)",
            limitations: "Cuff, posture, and timing change the reading. This app does not classify blood pressure.",
            references: [MetricLinks.systolic],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "bloodPressureDiastolic",
            displayName: "Diastolic blood pressure",
            category: .heart,
            unit: "mmHg",
            sources: ["Apple Health"],
            formula: nil,
            definition: "The diastolic number of a blood pressure reading recorded in Apple Health.",
            interpretation: "The value is kept as reported. \(noCutoff)",
            limitations: "Cuff, posture, and timing change the reading. This app does not classify blood pressure.",
            references: [MetricLinks.diastolic],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "appleExerciseTime",
            displayName: "Exercise time",
            category: .fitness,
            unit: "min",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Minutes Apple Health counts as exercise. Daily views add the samples for a day.",
            interpretation: "Compare one day with the same person's other days. \(noCutoff)",
            limitations: "The source decides which movement counts as exercise.",
            references: [MetricLinks.exercise],
            referenceConfirmation: .unconfirmed
        ),
        metric(
            id: "runningPower",
            displayName: "Running power",
            category: .fitness,
            unit: "W",
            sources: ["Apple Health"],
            formula: nil,
            definition: "Running power estimated by the source during a run, in watts.",
            interpretation: "The value is kept as reported. \(noCutoff)",
            limitations: "This is an estimate from the device, not a measured force.",
            references: [MetricLinks.runningPower],
            referenceConfirmation: .unconfirmed
        ),
    ]

    static func metric(
        id: String,
        displayName: String,
        category: MetricCategory,
        unit: String,
        sources: [String],
        formula: String?,
        definition: String,
        interpretation: String,
        limitations: String,
        references: [URL],
        validationStatus: MetricValidationStatus = .descriptiveOnly,
        referenceConfirmation: ReferenceConfirmation = .confirmed
    ) -> MetricDefinition {
        MetricDefinition(
            id: id,
            displayName: displayName,
            category: category,
            canonicalUnit: unit,
            sources: sources,
            formula: formula,
            definition: definition,
            interpretationGuideline: interpretation,
            limitations: limitations,
            references: references.map { MetricReference(url: $0, confirmation: referenceConfirmation) },
            validationStatus: validationStatus,
            personalBaselineOnly: true,
            clinicalReferenceRange: nil,
            clinicalReferenceRangeNote: notSet
        )
    }
}
