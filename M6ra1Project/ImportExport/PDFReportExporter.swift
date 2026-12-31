//
//  PDFReportExporter.swift
//  M6ra1Project
//

import AppKit
import Foundation

enum PDFReportExportError: Error, LocalizedError {
    case emptyOutput

    var errorDescription: String? {
        "La génération du rapport PDF a produit un flux vide."
    }
}

@MainActor
enum PDFReportExporter {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static func exportReportPDFData(
        project: ProjectModel,
        metrics: EarnedValueMetrics
    ) throws -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 points
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2

        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw PDFReportExportError.emptyOutput
        }

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 18),
            .foregroundColor: NSColor.labelColor
        ]
        let headerAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10),
            .foregroundColor: NSColor.labelColor
        ]

        var y: CGFloat = 0
        var pageIndex = 0

        func beginPage() {
            if pageIndex > 0 { ctx.endPage() }
            var mediaBox = pageRect
            ctx.beginPage(mediaBox: &mediaBox)
            pageIndex += 1
            y = pageRect.height - margin

            let header = "M6ra1Project — \(project.title)" as NSString
            header.draw(at: CGPoint(x: margin, y: y), withAttributes: titleAttrs)
            y -= 24

            let meta = "Début : \(dateFormatter.string(from: project.startDate))  |  Page \(pageIndex)" as NSString
            meta.draw(at: CGPoint(x: margin, y: y), withAttributes: headerAttrs)
            y -= 28
        }

        beginPage()

        let evLines = [
            String(format: "BAC : %.2f   |   PV : %.2f   |   EV : %.2f   |   AC : %.2f",
                   metrics.budgetAtCompletion, metrics.plannedValue, metrics.earnedValue, metrics.actualCost),
            String(format: "CPI : %.2f   |   SPI : %.2f   |   EAC : %.2f   |   VAC : %.2f",
                   metrics.cpi, metrics.spi, metrics.estimateAtCompletion, metrics.varianceAtCompletion)
        ]
        for line in evLines {
            (line as NSString).draw(
                in: CGRect(x: margin, y: y - 16, width: contentWidth, height: 18),
                withAttributes: bodyAttrs
            )
            y -= 22
        }
        y -= 10

        for task in project.tasks {
            if y < margin + 28 {
                beginPage()
            }
            let badge = task.isCritical ? "[CRIT]" : (task.isMilestone ? "[JAL]" : "[TÂCHE]")
            let line = "\(task.outlineNumber) \(badge) \(task.name) — \(task.durationDays)j — \(Int(task.percentComplete.rounded()))%"
            (line as NSString).draw(
                in: CGRect(x: margin, y: y - 16, width: contentWidth, height: 18),
                withAttributes: bodyAttrs
            )
            y -= 20
        }

        ctx.endPage()
        ctx.closePDF()

        let result = pdfData as Data
        guard !result.isEmpty else { throw PDFReportExportError.emptyOutput }
        return result
    }

    static func printReport(project: ProjectModel, metrics: EarnedValueMetrics) throws {
        let data = try exportReportPDFData(project: project, metrics: metrics)
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("M6ra1Project-Report-\(UUID().uuidString).pdf")
        try data.write(to: tempURL)

        let printInfo = NSPrintInfo.shared
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = false

        if let pdfView = NSTextView(frame: CGRect(x: 0, y: 0, width: 595, height: 842)) as NSTextView? {
            pdfView.string = "Rapport PDF généré : \(tempURL.lastPathComponent)"
            let op = NSPrintOperation(view: pdfView, printInfo: printInfo)
            op.showsPrintPanel = true
            op.run()
        }
    }
}

