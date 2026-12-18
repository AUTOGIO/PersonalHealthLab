import Foundation
import Vision
import ImageIO
import CoreGraphics

nonisolated struct ReportPage: Identifiable, Sendable {
    let id: Int
    let title: String
    let image: CGImage
    let lines: [String]
}

nonisolated enum LabReportReader {
    enum Failure: LocalizedError {
        case unreadable, locked, tooLarge
        var errorDescription: String? {
            switch self {
            case .unreadable: "Could not read this file. Choose a clear photo or a valid PDF."
            case .locked: "This PDF is locked. Choose an unlocked copy."
            case .tooLarge: "Select up to 20 pages per import. Split longer reports into smaller files."
            }
        }
    }
    static func raster(_ page: CGPDFPage) throws -> CGImage {
        let rect = page.getBoxRect(.cropBox)
        let rotated = page.rotationAngle % 180 != 0
        let w = rotated ? rect.height : rect.width
        let h = rotated ? rect.width : rect.height
        guard w.isFinite, h.isFinite, w > 0, h > 0 else { throw Failure.unreadable }
        let scale = 2500 / max(w,h)
        guard scale.isFinite, let ctx = CGContext(data:nil,width:Int(w*scale),height:Int(h*scale),bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw Failure.unreadable }
        let box = CGRect(x:0,y:0,width:ctx.width,height:ctx.height)
        ctx.setFillColor(gray:1,alpha:1)
        ctx.fill(box)
        ctx.concatenate(page.getDrawingTransform(.cropBox,rect:box,rotate:0,preserveAspectRatio:true))
        ctx.drawPDFPage(page)
        guard let image = ctx.makeImage() else { throw Failure.unreadable }
        return image
    }
    static func recognize(_ image:CGImage) async throws -> [String] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = [Locale.Language(identifier:"pt-BR"),Locale.Language(identifier:"en-US")]
        request.usesLanguageCorrection = false
        let observations = try await request.perform(on:image,orientation:.up)
        var rows = [[(CGRect,String)]]()
        for observation in observations.sorted(by:{ $0.boundingBox.cgRect.midY > $1.boundingBox.cgRect.midY }) {
            guard let text = observation.topCandidates(1).first?.string else { continue }
            let box = observation.boundingBox.cgRect
            if let last = rows.last?.first?.0, abs(last.midY-box.midY) < min(last.height,box.height)*0.55 {
                rows[rows.count-1].append((box,text))
            } else { rows.append([(box,text)]) }
        }
        return rows.map { $0.sorted { $0.0.minX < $1.0.minX }.map(\.1).joined(separator:"  ") }
    }
    @concurrent static func read(_ urls:[URL], progress:@Sendable (Int) async -> Void = { _ in }) async throws -> [ReportPage] {
        var pages = [ReportPage]()
        for url in urls {
            try Task.checkCancellation()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let pdf = url.pathExtension.lowercased() == "pdf" ? CGPDFDocument(url as CFURL) : nil
            if let pdf, !pdf.isUnlocked { throw Failure.locked }
            let source = pdf == nil ? CGImageSourceCreateWithURL(url as CFURL,nil) : nil
            let count = pdf?.numberOfPages ?? (source == nil ? 0 : 1)
            guard count > 0 else { throw Failure.unreadable }
            guard pages.count + count <= 20 else { throw Failure.tooLarge }
            for i in 0..<count {
                try Task.checkCancellation()
                await progress(pages.count+1)
                let image:CGImage
                if let page = pdf?.page(at:i+1) { image = try raster(page) }
                else if let source, let photo = CGImageSourceCreateThumbnailAtIndex(source,0,[
                    kCGImageSourceCreateThumbnailFromImageAlways:true,
                    kCGImageSourceCreateThumbnailWithTransform:true,
                    kCGImageSourceThumbnailMaxPixelSize:2600
                ] as CFDictionary) { image = photo }
                else { throw Failure.unreadable }
                let lines = try await recognize(image)
                pages.append(ReportPage(id:pages.count,title:"\(url.lastPathComponent) • \(i+1)/\(count)",image:image,lines:lines))
            }
        }
        return pages
    }
}

nonisolated struct LabDraft: Identifiable, Sendable {
    let id = UUID()
    let page:Int
    let evidence:String
    var test = ""
    var component = ""
    var value = ""
    var unit = ""
    var date = ""
    var checked = false
    var code:String { String(test.prefix(8)) }
    var isPanel:Bool { code == "40304361" || code == "40301397" }
    var analyte:String { code + "|" + (isPanel ? component.trimmingCharacters(in:.whitespacesAndNewlines) : String(test.dropFirst(9))) }
    var day:Date? {
        let parts = date.trimmingCharacters(in:.whitespacesAndNewlines).split(whereSeparator:{ "/.-".contains($0) }).compactMap { Int($0) }
        guard parts.count == 3, date.range(of:#"^\s*(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{4}|\d{4}-\d{2}-\d{2})\s*$"#,options:.regularExpression) != nil else { return nil }
        let year = max(parts[0],parts[2]), day = min(parts[0],parts[2])
        let cal = Calendar(identifier:.gregorian)
        guard year >= 1900, let d = cal.date(from:DateComponents(year:year,month:parts[1],day:day)),
              cal.component(.month,from:d) == parts[1], cal.component(.day,from:d) == day, d <= Date.now else { return nil }
        return d
    }
    var cleanUnit:String { unit.trimmingCharacters(in:.whitespacesAndNewlines) }
    var problem:String? {
        if test.isEmpty { return "Select a test." }
        if isPanel && (component.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || component.contains("|")) { return "Enter the panel component." }
        if day == nil { return "Check collection date (DD/MM/YYYY)." }
        if value.range(of:#"^\s*[0-9]+([.,][0-9]+)?\s*$"#,options:.regularExpression) == nil || Double(value.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:"."))?.isFinite != true { return "Enter an exact numeric result. Exclude inequalities." }
        if !cleanUnit.contains(where:{ $0.isLetter || $0 == "%" }) { return "Check the unit." }
        return nil
    }
}

nonisolated enum LabReportParser {
    static func fold(_ s:String) -> String {
        s.folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"pt_BR"))
            .replacingOccurrences(of:"[^a-z0-9]+",with:" ",options:.regularExpression).trimmingCharacters(in:.whitespaces)
    }
    static let aliases:[String:[String]] = [
        "40301150":["uric acid"],"40301397":["bilirrubina","bilirubin","bilirrubinas"],
        "40301583":["hdl","hdl cholesterol"],"40301591":["ldl","ldl cholesterol"],
        "40301605":["total cholesterol"],"40301630":["creatinine"],"40301990":["ggt","gama glutamil transferase","gamma gt"],
        "40302040":["glicose","glicemia","glucose"],"40302733":["hba1c","hemoglobina glicosilada","a1c"],
        "40302318":["potassio","potassium"],"40316130":["psa livre","free psa"],"40316149":["total psa"],
        "40302423":["sodio","sodium"],"40316556":["t3"],"40316491":["free t4"],
        "40302504":["tgo","ast"],"40302512":["tgp","alt"],"40302547":["triglicerides","triglycerides"],
        "40316521":["tsh"],"40302580":["urea"],"40316572":["vitamin b12","b12"],"40302830":["vitamina d","vitamin d","25 oh vitamina d","25 hidroxivitamina d"]
    ]
    static let components = ["hemoglobina","hematocrito","hemacias","leucocitos","plaquetas","neutrofilos","linfocitos","monocitos","eosinofilos","basofilos","vcm","hcm","chcm","rdw","hemoglobin","platelets","wbc","rbc","hematocrit"]
    static func match(_ line:String,tests:[String]) -> (String,String)? {
        let name = " " + fold(line) + " "
        var best:(String,String)?
        for test in tests {
            let code = String(test.prefix(8))
            for term in [fold(String(test.dropFirst(9)))] + (aliases[code] ?? []) where name.contains(" "+term+" ") {
                if term.count > (best?.1.count ?? 0) { best = (test,term) }
            }
        }
        if let test = best?.0 {
            if test.hasPrefix("40301397") {
                for (key,label) in [("indireta","Indireta"),("direta","Direta"),("indirect","Indireta"),("direct","Direta"),("total","Total")] where name.contains(" "+key+" ") { return (test,label) }
            }
            return (test,"")
        }
        if let item = components.first(where:{ name.contains(" "+$0+" ") }), let panel = tests.first(where:{ $0.hasPrefix("40304361") }) {
            return (panel,item.capitalized)
        }
        return nil
    }
    static func collectionDate(_ lines:[String]) -> String {
        var dates = Set<String>()
        for line in lines {
            let text = fold(line)
            guard ["coleta","colheita","coletado","collected","collection"].contains(where:text.contains) else { continue }
            let pattern = #"\b(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{4}|\d{4}-\d{2}-\d{2})\b"#
            guard let regex = try? NSRegularExpression(pattern:pattern) else { continue }
            for m in regex.matches(in:line,range:NSRange(line.startIndex...,in:line)) {
                if let range = Range(m.range,in:line) { dates.insert(String(line[range])) }
            }
        }
        return dates.count == 1 ? dates.first! : ""
    }
    static func parse(_ lines:[String],page:Int,tests:[String]) -> [LabDraft] {
        let date = collectionDate(lines)
        var drafts = [LabDraft]()
        var pending:(String,String,String)?
        let pattern = #"(?i)(?<![\p{L}\d.,/+-])([<>≤≥]?\s*\d+(?:[.,]\d+)*)\s*((?:milh[oõ]es|mil|10\^?\d+)?\s*/(?:mm[³3]|[uµμ]l)|%|(?:[numµμpk]?g|[munµμ]?ui|[munµμ]?iu|[munµμ]?u|[munµμ]?mol|meq|mm|fl|pg|[munµμ]?l)(?:\s*/\s*(?:[dmµμu]?l|mm[³3]|mol|h|g))?)(?![\p{L}\d/])"#
        guard let regex = try? NSRegularExpression(pattern:pattern) else { return [] }
        for original in lines {
            var line = original
            if let r = line.range(of:#"(?i)\b(?:ref(?:er[eê]ncia|erence)?\b|intervalo\b|valores? de ref|anterior\b|previous\b)"#,options:.regularExpression) { line = String(line[..<r.lowerBound]) }
            let matched = match(line,tests:tests)
            if let matched { pending = (matched.0,matched.1,original) }
            let label = fold(line)
            let explicit = label.hasPrefix("resultado ") || label.hasPrefix("result ")
            let hits = regex.matches(in:line,range:NSRange(line.startIndex...,in:line))
            guard let m = hits.first, let n = Range(m.range(at:1),in:line), let u = Range(m.range(at:2),in:line) else {
                // A unit may be in a separate column. Preserve only an explicit result,
                // never a bare number on an order, a reference interval or a date.
                if explicit, let pendingRow = pending,
                   let range = line.range(of:#"(?i)^(?:resultado|result)\s*[:=]?\s*\d+(?:[.,]\d+)?\s*$"#,options:.regularExpression),
                   let number = line[range].range(of:#"\d+(?:[.,]\d+)?"#,options:.regularExpression) {
                    drafts.append(LabDraft(page:page,evidence:pendingRow.2+" → "+original,test:pendingRow.0,component:pendingRow.1,value:String(line[number]),date:date))
                    pending = nil
                    continue
                }
                if matched == nil && !(label.hasPrefix("material") || label.hasPrefix("metodo")) { pending = nil }
                continue
            }
            let prefix = String(line[..<n.lowerBound]).trimmingCharacters(in:.whitespaces)
            guard !prefix.hasSuffix("-"), !prefix.hasSuffix("–"), !fold(prefix).hasSuffix(" a"), !prefix.hasSuffix("<"), !prefix.hasSuffix(">") else { pending = nil; continue }
            let source = matched != nil || explicit || prefix.isEmpty ? pending : nil
            guard source != nil || explicit || (matched == nil && !prefix.isEmpty && !label.hasPrefix("valor")) else { pending = nil; continue }
            if prefix.hasSuffix("≤") || prefix.hasSuffix("≥") || prefix.hasSuffix("−") { pending = nil; continue }
            let evidence = source.map { $0.2 == original ? original : $0.2+" → "+original } ?? original
            drafts.append(LabDraft(page:page,evidence:evidence,test:source?.0 ?? "",component:source?.1 ?? "",value:String(line[n]).trimmingCharacters(in:.whitespaces),unit:String(line[u]).trimmingCharacters(in:.whitespaces),date:date))
            pending = nil
        }
        return drafts
    }
}
