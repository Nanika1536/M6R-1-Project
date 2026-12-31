//
//  CSVExcelExporter.swift
//  M6ra1Project
//

import Foundation

enum CSVExcelExporter {
    static func exportTasksCSVData(
        project: ProjectModel,
        metrics: EarnedValueMetrics? = nil,
        separator: String = ";"
    ) throws -> Data {
        var lines: [String] = []
        let sep = separator

        lines.append([
            escape(text: "Rapport des coûts (\(project.currencyCode))", sep: sep),
            escape(text: project.title, sep: sep)
        ].joined(separator: sep))
        lines.append("")
        lines.append(["Phase", "Budget", "Référence", "Écart", "Réel", "Restant"].joined(separator: sep))

        var sumBudget = 0.0
        var sumBase = 0.0
        var sumVariance = 0.0
        var sumActual = 0.0
        var sumRemaining = 0.0

        for task in project.tasks {
            let budget = task.baseline?.plannedCost ?? max(Double(max(task.durationDays, 1)) * 100, task.actualCost)
            let baseline = task.baseline?.plannedCost ?? budget
            let variance = budget - baseline
            let remaining = max(0, budget - task.actualCost)

            sumBudget += budget
            sumBase += baseline
            sumVariance += variance
            sumActual += task.actualCost
            sumRemaining += remaining

            let row = [
                escape(text: task.name, sep: sep),
                formatNum(budget),
                formatNum(baseline),
                formatSigned(variance),
                formatNum(task.actualCost),
                formatNum(remaining)
            ]
            lines.append(row.joined(separator: sep))
        }

        lines.append([
            "Total",
            formatNum(sumBudget),
            formatNum(sumBase),
            formatSigned(sumVariance),
            formatNum(sumActual),
            formatNum(sumRemaining)
        ].joined(separator: sep))

        if let m = metrics {
            lines.append("")
            lines.append("Valeur acquise")
            lines.append(["VP (CBTP)", formatNum(m.plannedValue)].joined(separator: sep))
            lines.append(["VA (CBTE)", formatNum(m.earnedValue)].joined(separator: sep))
            lines.append(["CR (CRTE)", formatNum(m.actualCost)].joined(separator: sep))
            lines.append(["SPI = VA/VP", String(format: "%.2f", m.spi)].joined(separator: sep))
            lines.append(["CPI = VA/CR", String(format: "%.2f", m.cpi)].joined(separator: sep))
        }

        let csv = lines.joined(separator: "\n")
        return Data(csv.utf8)
    }

    private static func formatNum(_ v: Double) -> String {
        String(format: "%.0f", v)
    }

    private static func formatSigned(_ v: Double) -> String {
        if v > 0 { return "+\(Int(v.rounded()))" }
        return "\(Int(v.rounded()))"
    }

    private static func escape(text: String, sep: String) -> String {
        if text.contains(sep) || text.contains("\"") || text.contains("\n") {
            return "\"\(text.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return text
    }
}
