import Foundation
import Testing
@testable import PersonalHealthLab

struct WorkspaceAIReviewTests {
    private var snapshot:HealthSnapshot {
        var value = HealthSnapshot(series:[
            "Sleep":["2026-12-31":99,"2027-01-01":6,"2027-01-02":7],
            "HRV":["2027-01-01":30,"2027-01-02":40],
            "Resting HR":["2027-01-01":57],
            "Pulse":["2027-01-01":61],
            "Respiration":["2027-01-01":15],
            "Exercise":["2027-01-01":35]
        ],ecgs:["2026-12-31 old":[9999999,8888888],"2027-01-01 rest":[1234567,2345678],"2027-01-02 exercise":[3456789,4567890]])
        value.ecgDetails = ["2027-01-01 rest":ECGDetails(classification:"FAKE resting",symptoms:"PRIVATE-SYMPTOM-TEXT"),"2027-01-02 exercise":ECGDetails(classification:"FAKE exercise",symptoms:"")]
        return value
    }
    @Test func eachWorkspaceHasItsOwnContextAndSyntheticLabel() {
        for workspace in Workspace.allCases {
            let report = WorkspaceAIReview.report(workspace:workspace,snapshot:snapshot,scope:.study2027,timeframe:.all,synthetic:true)
            #expect(report.contains("Workspace: "+workspace.title))
            #expect(report.contains("FAKE • SYNTHETIC SESSION"))
        }
    }
    @Test func ecgReportKeepsGroupsAndExcludesWaveformsAndSymptoms() {
        let labels:[String:ECGRecordingContext] = ["2027-01-01 rest":.resting,"2027-01-02 exercise":.postExercise]
        let report = WorkspaceAIReview.report(workspace:.ecg,snapshot:snapshot,scope:.study2027,timeframe:.all,selection:WorkspaceAISelection(workspace:.ecg,ecgGroup:.resting,ecgKey:"2027-01-01 rest"),ecgContexts:labels)
        #expect(report.contains("Resting | 1 | FAKE resting: 1"))
        #expect(!report.contains("FAKE exercise: 1"))
        #expect(!report.contains("1234567") && !report.contains("PRIVATE-SYMPTOM-TEXT") && !report.contains("9999999"))
        #expect(report.contains("Selected ECG: Resting"))
    }
    @Test func selectedCorrelationAndStudyBoundaryAreRespected() {
        let report = WorkspaceAIReview.report(workspace:.correlation,snapshot:snapshot,scope:.study2027,timeframe:.all,selection:WorkspaceAISelection(workspace:.correlation,metrics:["Sleep","HRV"]))
        #expect(report.contains("Sleep × HRV") && report.contains("6.50"))
        #expect(!report.contains("2026-12-31") && !report.contains("99.00"))
        #expect(!report.contains("Exercise |"))
    }
    @Test func labsSeparateUnitsAndExcludeHistoricalValues() {
        let rows = [WorkspaceAIReview.LabRow(name:"FAKE marker",unit:"u",day:"2026-12-31",value:9999,verified:true),
                    WorkspaceAIReview.LabRow(name:"FAKE marker",unit:"u",day:"2027-01-01",value:7,verified:true),
                    WorkspaceAIReview.LabRow(name:"FAKE marker",unit:"v",day:"2027-01-02",value:8,verified:false)]
        let report = WorkspaceAIReview.report(workspace:.labs,snapshot:snapshot,scope:.study2027,timeframe:.all,labs:rows)
        #expect(report.contains("FAKE marker | u | 1 | 1"))
        #expect(report.contains("FAKE marker | v | 1 | 0"))
        #expect(!report.contains("9999"))
    }
    @Test func therapySourcesNeverMergeAndAdministrativeReportsOmitValues() {
        let report = WorkspaceAIReview.report(workspace:.therapy,snapshot:snapshot,scope:.study2027,timeframe:.all,supplemental:[
            StudyReview.csvUsage:["2027-01-01":5],StudyReview.myAirUsage:["2027-01-01":6]
        ])
        #expect(report.contains("Imported CPAP CSV") && report.contains("Reviewed myAir screenshots"))
        let data = WorkspaceAIReview.report(workspace:.ingestion,snapshot:snapshot,scope:.study2027,timeframe:.all)
        #expect(data.contains("Data availability") && !data.contains("6.50"))
    }
}
