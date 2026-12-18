import Foundation
import SwiftData
import Testing
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
@testable import PersonalHealthLab

@MainActor struct LabReportTests {
    let tests = ["40302040 Glicose (glicemia)","40302733 Hemoglobina glicada","40304361 Hemograma completo","40301583 Colesterol HDL","40301397 Bilirrubinas total e frações","40316521 TSH"]
    @Test func portugueseAndEnglish() throws {
        let rows = LabReportParser.parse(["Data da coleta: 03/02/2025","Glicose em jejum","Resultado: 92,4 mg/dL","Referência: 50 a 120 mg/dL","HbA1c 5.3 %","HDL cholesterol 55 mg/dL","Hemoglobina 13,8 g/dL","Bilirrubina direta 0,3 mg/dL","TSH 1,7 µUI/mL"],page:0,tests:tests)
        #expect(rows.map(\.code) == ["40302040","40302733","40301583","40304361","40301397","40316521"])
        #expect(rows.allSatisfy { !$0.checked && $0.problem == nil })
        #expect(rows.first?.value == "92,4")
        #expect(rows.first?.date == "03/02/2025")
        #expect(rows.last?.unit == "µUI/mL")
    }
    @Test func orderAndRangesAreNotResults() {
        let rows = LabReportParser.parse(["Solicito","GLICOSE (GLICEMIA) (40302040)","HEMOGRAMA COMPLETO (40304361)","Data: 15/10/2025","Referência 10 - 20 mg/dL","Glicose 70 a 99 mg/dL"],page:0,tests:tests)
        #expect(rows.isEmpty)
        #expect(LabReportParser.collectionDate(["Nascimento: 10/10/2000","Order date 10/10/2020"]).isEmpty)
        #expect(LabReportParser.collectionDate(["Coleta 10/10/2020","Coleta 12/10/2020"]).isEmpty)
        #expect(LabDraft(page:0,evidence:"",date:"31/02/2025").day == nil)
        #expect(LabDraft(page:0,evidence:"",date:"2025-02-03").day != nil)
        let qualified = LabReportParser.parse(["Coleta 10/10/2020","Glicose <5 mg/dL"],page:0,tests:tests)
        #expect(qualified.first?.problem != nil)
    }
    @Test func missingUnitRequiresCorrection() throws {
        let rows = LabReportParser.parse(["Coleta 03/02/2025","Glicose","Resultado: 92,4"],page:2,tests:tests)
        let row = try #require(rows.first)
        #expect(row.value == "92,4" && row.unit.isEmpty && row.problem != nil && !row.checked)
    }
    @Test func reviewIsAtomicAndRespectsCorrections() throws {
        let container = try HealthLabStore.makeContainer(inMemory:true)
        var rows = LabReportParser.parse(["Glicose 92 mg/dL","HbA1c 5.3 %"],page:0,tests:tests)
        try #require(rows.count == 2)
        #expect(throws:LabBatch.Failure.self) { try LabBatch.save(rows,tests:tests,container:container) }
        rows[0].date = "02/02/2025"
        rows[0].value = "5,1"
        rows[0].unit = "mmol/L"
        rows[0].checked = true
        rows[1].checked = true
        #expect(throws:LabBatch.Failure.self) { try LabBatch.save(rows,tests:tests,container:container) }
        #expect(try container.mainContext.fetchCount(FetchDescriptor<LabResult>()) == 0)
        rows[1].checked = false
        try LabBatch.save(rows,tests:tests,container:container)
        #expect(throws:LabBatch.Failure.self) { try LabBatch.save(rows,tests:tests,container:container) }
        let saved = try container.mainContext.fetch(FetchDescriptor<LabResult>())
        #expect(saved.count == 1)
        #expect(saved.first?.value == 5.1)
        #expect(saved.first?.unit == "mmol/L")
        #expect(saved.first?.collectedAt == rows[0].day)
    }
    private func render(_ ctx:CGContext) {
        ctx.setFillColor(gray:1,alpha:1)
        ctx.fill(CGRect(x:0,y:0,width:1200,height:700))
        let attributes = [NSAttributedString.Key(kCTFontAttributeName as String):CTFontCreateWithName("Helvetica" as CFString,54,nil)]
        ctx.setFillColor(gray:0,alpha:1)
        for (i,text) in ["SYNTHETIC REPORT","Coleta: 03/02/2025","Glicose 92 mg/dL"].enumerated() {
            ctx.textPosition = CGPoint(x:80,y:540-i*130)
            CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:attributes)),ctx)
        }
    }
    @Test func visionReadsImageAndBothPDFPages() async throws {
        let folder = URL.temporaryDirectory.appending(path:UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:folder) }
        let photo = folder.appending(path:"synthetic.jpg")
        let pdf = folder.appending(path:"synthetic.pdf")
        let bitmap = try #require(CGContext(data:nil,width:1200,height:700,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
        render(bitmap)
        let dest = try #require(CGImageDestinationCreateWithURL(photo as CFURL,UTType.jpeg.identifier as CFString,1,nil))
        CGImageDestinationAddImage(dest,try #require(bitmap.makeImage()),nil)
        try #require(CGImageDestinationFinalize(dest))
        var rect = CGRect(x:0,y:0,width:1200,height:700)
        let doc = try #require(CGContext(pdf as CFURL,mediaBox:&rect,nil))
        for _ in 0..<2 { doc.beginPDFPage(nil); render(doc); doc.endPDFPage() }
        doc.closePDF()
        let pages = try await LabReportReader.read([photo,pdf])
        #expect(pages.count == 3)
        for page in pages {
            let rows = LabReportParser.parse(page.lines,page:page.id,tests:tests)
            #expect(rows.first?.code == "40302040")
            #expect(rows.first?.value == "92")
            #expect(rows.first?.day != nil)
        }
    }
}
