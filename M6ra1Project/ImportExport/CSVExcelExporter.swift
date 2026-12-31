//
//  CSVExcelExporter.swift
//  M6ra1Project
//

import Foundation

enum CSVExcelExportError: Error, LocalizedError {
    case encodingFailed

    var errorDescription: String? {
        "Impossible d'encoder l'export CSV/Excel en UTF-8."
    }
}

enum CSVExcelExporter {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func exportTasksCSVData(
        project: ProjectModel,
        separator: String = ";"
    ) throws -> Data {
        let headers = [
            "WBS",
            "Niveau",
            "Nom",
            "Type",
            "Mode",
            "Durée (j)",
            "Début",
            "Fin",
            "Avancement (%)",
            "Critique",
            "Marge totale (j)",
            "Coût prévu (ligne de base)",
            "Coût réel",
            "Notes"
        ]

        var lines: [String] = [headers.map { escape(value: $0, separator: separator) }.joined(separator: separator)]

        for task in project.tasks {
            let kindLabel = task.isSummary ? "Résumé" : (task.isMilestone ? "Jalon" : "Tâche")
            let modeLabel = task.schedulingMode == .manual ? "Manuel" : "Auto"
            let plannedCost = task.baseline?.plannedCost ?? 0

            let row = [
                task.outlineNumber,
                "\(task.level)",
                task.name,
                kindLabel,
                modeLabel,
                "\(task.durationDays)",
                dateFormatter.string(from: task.startDate),
                dateFormatter.string(from: task.endDate),
                String(format: "%.1f", task.percentComplete),
                task.isCritical ? "Oui" : "Non",
                "\(task.totalSlackDays)",
                String(format: "%.2f", plannedCost),
                String(format: "%.2f", task.actualCost),
                task.notes
            ]
            lines.append(row.map { escape(value: $0, separator: separator) }.joined(separator: separator))
        }

        let content = "\u{FEFF}" + lines.joined(separator: "\n")
        guard let data = content.data(using: .utf8) else {
            throw CSVExcelExportError.encodingFailed
        }
        return data
    }

    static func exportResourcesCSVData(
        project: ProjectModel,
        separator: String = ";"
    ) throws -> Data {
        let headers = ["Ressource", "Type", "Taux horaire", "Capacité max (%)"]
        var lines: [String] = [headers.map { escape(value: $0, separator: separator) }.joined(separator: separator)]

        for res in project.resources {
            let row = [
                res.name,
                res.kind.rawValue,
                String(format: "%.2f", res.hourlyRate),
                String(format: "%.0f", res.maxUnits * 100.0)
            ]
            lines.append(row.map { escape(value: $0, separator: separator) }.joined(separator: separator))
        }

        let content = "\u{FEFF}" + lines.joined(separator: "\n")
        guard let data = content.data(using: .utf8) else {
            throw CSVExcelExportError.encodingFailed
        }
        return data
    }

    private static func escape(value: String, separator: String) -> String {
        let sanitized = value.replacingOccurrences(of: "\r\n", with: " ").replacingOccurrences(of: "\n", with: " ")
        let needsQuotes = sanitized.contains(separator) || sanitized.contains("\"") || sanitized.contains(",")
        let doubled = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        return needsQuotes ? "\"\(doubled)\"" : doubled
    }
}
