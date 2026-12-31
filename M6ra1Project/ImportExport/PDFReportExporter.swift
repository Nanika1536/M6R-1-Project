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
        f.dateStyle = .short
        f.timeStyle = .none
        return f
    }()

    static func exportReportPDFData(
        project: ProjectModel,
        metrics: EarnedValueMetrics
    ) throws -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4
        let marginX: CGFloat = 36
        let contentWidth = pageRect.width - marginX * 2

        let navyHeader = NSColor(calibratedRed: 0.06, green: 0.09, blue: 0.14, alpha: 1.0)
        let cardBg = NSColor(calibratedRed: 0.95, green: 0.96, blue: 0.98, alpha: 1.0)
        let tableHeaderBg = NSColor(calibratedRed: 0.93, green: 0.94, blue: 0.96, alpha: 1.0)
        let accentBlue = NSColor(calibratedRed: 0.02, green: 0.37, blue: 0.88, alpha: 1.0)
        let alertRed = NSColor(calibratedRed: 0.78, green: 0.18, blue: 0.22, alpha: 1.0)
        let borderGray = NSColor(calibratedRed: 0.84, green: 0.86, blue: 0.90, alpha: 1.0)
        let mutedGray = NSColor(calibratedRed: 0.42, green: 0.45, blue: 0.50, alpha: 1.0)

        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw PDFReportExportError.emptyOutput
        }

        let graphicsContext = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphicsContext
        defer { NSGraphicsContext.restoreGraphicsState() }

        let fmtMoney: (Double) -> String = { amount in
            CurrencyCatalog.format(
                amount: amount,
                currencyCode: project.currencyCode,
                exchangeRate: project.exchangeRateToBase
            )
        }

        // Calcul agrégé par phase / tâche principale
        let rows = buildPhaseRows(from: project)
        let totalBudget = rows.reduce(0) { $0 + $1.budget }
        let totalBaseline = rows.reduce(0) { $0 + $1.baseline }
        let totalActual = rows.reduce(0) { $0 + $1.actual }
        let progressPct = metrics.budgetAtCompletion > 0
            ? Int((metrics.earnedValue / metrics.budgetAtCompletion * 100).rounded())
            : 0

        let pagesCount = 1
        var mediaBox = pageRect
        ctx.beginPage(mediaBox: &mediaBox)

        // Bandeau supérieur sombre
        let bannerHeight: CGFloat = 86
        navyHeader.setFill()
        NSBezierPath(rect: CGRect(x: 0, y: pageRect.height - bannerHeight, width: pageRect.width, height: bannerHeight)).fill()

        ("Rapport d'avancement" as NSString).draw(
            at: CGPoint(x: marginX, y: pageRect.height - 40),
            withAttributes: [
                .font: NSFont.boldSystemFont(ofSize: 22),
                .foregroundColor: NSColor.white
            ]
        )
        let subtitle = "M6Ra1 · \(project.title) · Date d'état : \(dateFormatter.string(from: Date())) · \(project.currencyCode)"
        (subtitle as NSString).draw(
            at: CGPoint(x: marginX, y: pageRect.height - 64),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 10.5),
                .foregroundColor: NSColor(white: 0.85, alpha: 1.0)
            ]
        )

        // 4 cartes KPI
        var y = pageRect.height - bannerHeight - 24
        let cardGap: CGFloat = 12
        let cardWidth = (contentWidth - cardGap * 3) / 4
        let cardHeight: CGFloat = 62

        let kpis: [(String, String)] = [
            ("Avancement", "\(progressPct) %"),
            ("Coût réel", fmtMoney(metrics.actualCost)),
            ("SPI", String(format: "%.2f", metrics.spi)),
            ("CPI", String(format: "%.2f", metrics.cpi))
        ]

        for (index, kpi) in kpis.enumerated() {
            let x = marginX + CGFloat(index) * (cardWidth + cardGap)
            let rect = CGRect(x: x, y: y - cardHeight, width: cardWidth, height: cardHeight)
            cardBg.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8).fill()

            (kpi.0 as NSString).draw(
                at: CGPoint(x: x + 14, y: rect.maxY - 22),
                withAttributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: mutedGray]
            )
            (kpi.1 as NSString).draw(
                at: CGPoint(x: x + 14, y: rect.minY + 14),
                withAttributes: [.font: NSFont.boldSystemFont(ofSize: 17), .foregroundColor: NSColor.black]
            )
        }

        // Section Coûts par phase
        y -= cardHeight + 28
        ("Coûts par phase (\(project.currencyCode))" as NSString).draw(
            at: CGPoint(x: marginX, y: y),
            withAttributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: accentBlue]
        )
        y -= 24

        let colWidths: [CGFloat] = [contentWidth * 0.46, contentWidth * 0.18, contentWidth * 0.18, contentWidth * 0.18]
        let headers = ["Phase", "Budget", "Référence", "Réel"]

        // En-tête tableau
        tableHeaderBg.setFill()
        NSBezierPath(rect: CGRect(x: marginX, y: y - 22, width: contentWidth, height: 24)).fill()
        var cx = marginX
        for (i, h) in headers.enumerated() {
            let align: NSTextAlignment = i == 0 ? .left : .right
            let style = NSMutableParagraphStyle()
            style.alignment = align
            (h as NSString).draw(
                in: CGRect(x: cx + 8, y: y - 18, width: colWidths[i] - 16, height: 18),
                withAttributes: [
                    .font: NSFont.boldSystemFont(ofSize: 10),
                    .foregroundColor: NSColor.black,
                    .paragraphStyle: style
                ]
            )
            cx += colWidths[i]
        }
        y -= 24

        for row in rows.prefix(8) {
            let values = [row.name, fmtMoney(row.budget), fmtMoney(row.baseline), fmtMoney(row.actual)]
            cx = marginX
            for (i, val) in values.enumerated() {
                let style = NSMutableParagraphStyle()
                style.alignment = i == 0 ? .left : .right
                (val as NSString).draw(
                    in: CGRect(x: cx + 8, y: y - 18, width: colWidths[i] - 16, height: 18),
                    withAttributes: [
                        .font: NSFont.systemFont(ofSize: 10),
                        .foregroundColor: NSColor.black,
                        .paragraphStyle: style
                    ]
                )
                cx += colWidths[i]
            }
            borderGray.setStroke()
            let line = NSBezierPath()
            line.move(to: CGPoint(x: marginX, y: y - 24))
            line.line(to: CGPoint(x: marginX + contentWidth, y: y - 24))
            line.lineWidth = 0.6
            line.stroke()
            y -= 25
        }

        // Ligne Total
        let totalVals = ["Total", fmtMoney(totalBudget), fmtMoney(totalBaseline), fmtMoney(totalActual)]
        cx = marginX
        for (i, val) in totalVals.enumerated() {
            let style = NSMutableParagraphStyle()
            style.alignment = i == 0 ? .left : .right
            (val as NSString).draw(
                in: CGRect(x: cx + 8, y: y - 18, width: colWidths[i] - 16, height: 18),
                withAttributes: [
                    .font: NSFont.boldSystemFont(ofSize: 10.5),
                    .foregroundColor: NSColor.black,
                    .paragraphStyle: style
                ]
            )
            cx += colWidths[i]
        }

        // Section Calendrier (barres bleues)
        y -= 44
        ("Calendrier" as NSString).draw(
            at: CGPoint(x: marginX, y: y),
            withAttributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: accentBlue]
        )
        y -= 24

        let totalSpan = max(
            project.tasks.map { $0.endDate.timeIntervalSince(project.startDate) }.max() ?? 1,
            86400
        )
        let barAreaX = marginX + 145
        let barAreaW = contentWidth - 145

        for row in rows.prefix(5) {
            (String(row.name.prefix(20)) as NSString).draw(
                at: CGPoint(x: marginX, y: y - 14),
                withAttributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.black]
            )
            let startRatio = max(0, min(1, row.startOffset / totalSpan))
            let widthRatio = max(0.08, min(1 - startRatio, row.durationSpan / totalSpan))
            let barRect = CGRect(
                x: barAreaX + barAreaW * startRatio,
                y: y - 14,
                width: barAreaW * widthRatio,
                height: 12
            )
            accentBlue.setFill()
            NSBezierPath(roundedRect: barRect, xRadius: 5, yRadius: 5).fill()
            y -= 24
        }

        // Section Jalons et points d'attention
        y -= 22
        ("Jalons et points d'attention" as NSString).draw(
            at: CGPoint(x: marginX, y: y),
            withAttributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: accentBlue]
        )
        y -= 22

        let milestones = project.tasks.filter(\.isMilestone).prefix(3)
        for m in milestones {
            ("◆ \(m.name) : \(dateFormatter.string(from: m.endDate))" as NSString).draw(
                at: CGPoint(x: marginX, y: y - 14),
                withAttributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.black]
            )
            y -= 20
        }

        let criticals = project.tasks.filter(\.isCritical).prefix(2)
        for c in criticals {
            ("! \(c.name) : tâche critique à surveiller" as NSString).draw(
                at: CGPoint(x: marginX, y: y - 14),
                withAttributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: alertRed]
            )
            y -= 20
        }

        // Pied de page
        ("Généré par M6Ra1" as NSString).draw(
            at: CGPoint(x: marginX, y: 26),
            withAttributes: [.font: NSFont.systemFont(ofSize: 9.5), .foregroundColor: mutedGray]
        )
        let pageText = "Page 1 / \(pagesCount)" as NSString
        let pageSize = pageText.size(withAttributes: [.font: NSFont.systemFont(ofSize: 9.5)])
        pageText.draw(
            at: CGPoint(x: pageRect.width - marginX - pageSize.width, y: 26),
            withAttributes: [.font: NSFont.systemFont(ofSize: 9.5), .foregroundColor: mutedGray]
        )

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

        let textView = NSTextView(frame: CGRect(x: 0, y: 0, width: 595, height: 842))
        textView.string = "Rapport PDF généré : \(tempURL.lastPathComponent)"
        let op = NSPrintOperation(view: textView, printInfo: printInfo)
        op.showsPrintPanel = true
        op.run()
    }

    private struct PhaseRow {
        let name: String
        let budget: Double
        let baseline: Double
        let actual: Double
        let startOffset: TimeInterval
        let durationSpan: TimeInterval
    }

    private static func buildPhaseRows(from project: ProjectModel) -> [PhaseRow] {
        let source = project.tasks.filter { $0.level <= 1 }
        let items = source.isEmpty ? project.tasks : source
        return items.map { task in
            let budget = task.baseline?.plannedCost ?? max(Double(max(task.durationDays, 1)) * 100, task.actualCost)
            let baseline = task.baseline?.plannedCost ?? budget
            let startOffset = max(0, task.startDate.timeIntervalSince(project.startDate))
            let durationSpan = max(86400, task.endDate.timeIntervalSince(task.startDate))
            return PhaseRow(
                name: task.name,
                budget: budget,
                baseline: baseline,
                actual: task.actualCost,
                startOffset: startOffset,
                durationSpan: durationSpan
            )
        }
    }
}
