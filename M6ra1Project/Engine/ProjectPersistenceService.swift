//
//  ProjectPersistenceService.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import Foundation
import UniformTypeIdentifiers

enum ProjectPersistenceError: LocalizedError {
    case invalidUTF8

    var errorDescription: String? {
        switch self {
        case .invalidUTF8:
            return "Impossible d'encoder le fichier XML en UTF-8."
        }
    }
}

struct ProjectPersistenceService {
    static let nativeProjectType = UTType(filenameExtension: "json") ?? .json

    static func encodeNativeProject(_ project: ProjectModel) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(project)
    }

    static func decodeNativeProject(from data: Data) throws -> ProjectModel {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ProjectModel.self, from: data)
    }

    static func exportMSPDIXMLData(for project: ProjectModel) throws -> Data {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime]

        let taskIndexByID: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: project.tasks.enumerated().map { ($0.element.id, $0.offset + 1) }
        )
        let resourceIndexByID: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: project.resources.enumerated().map { ($0.element.id, $0.offset + 1) }
        )

        var lines: [String] = []
        lines.append(#"<?xml version="1.0" encoding="UTF-8"?>"#)
        lines.append(#"<Project xmlns="http://schemas.microsoft.com/project">"#)
        lines.append("  <Name>\(xmlEscape(project.title))</Name>")
        lines.append("  <Title>\(xmlEscape(project.title))</Title>")
        lines.append("  <StartDate>\(iso.string(from: project.startDate))</StartDate>")
        lines.append("  <CurrencyCode>\(xmlEscape(project.currencyCode))</CurrencyCode>")

        lines.append("  <Tasks>")
        for (idx, task) in project.tasks.enumerated() {
            let uid = idx + 1
            let isMilestone = task.durationDays == 0
            let links = project.dependencies.filter { $0.successorId == task.id }

            lines.append("    <Task>")
            lines.append("      <UID>\(uid)</UID>")
            lines.append("      <ID>\(uid)</ID>")
            lines.append("      <Name>\(xmlEscape(task.name))</Name>")
            lines.append("      <OutlineNumber>\(xmlEscape(task.outlineNumber))</OutlineNumber>")
            lines.append("      <OutlineLevel>\(max(1, task.level))</OutlineLevel>")
            lines.append("      <Start>\(iso.string(from: task.startDate))</Start>")
            lines.append("      <Finish>\(iso.string(from: task.endDate))</Finish>")
            lines.append("      <Duration>PT\(max(0, task.durationDays) * 8)H0M0S</Duration>")
            lines.append("      <Milestone>\(isMilestone ? 1 : 0)</Milestone>")
            lines.append("      <Summary>\(task.isSummary ? 1 : 0)</Summary>")
            lines.append("      <PercentComplete>\(Int(task.percentComplete))</PercentComplete>")
            lines.append("      <Critical>\(task.isCritical ? 1 : 0)</Critical>")
            for dep in links {
                if let predUID = taskIndexByID[dep.predecessorId] {
                    lines.append("      <PredecessorLink>")
                    lines.append("        <PredecessorUID>\(predUID)</PredecessorUID>")
                    lines.append("        <Type>\(mspdiLinkType(dep.type))</Type>")
                    lines.append("      </PredecessorLink>")
                }
            }
            lines.append("    </Task>")
        }
        lines.append("  </Tasks>")

        lines.append("  <Resources>")
        for (idx, res) in project.resources.enumerated() {
            let uid = idx + 1
            lines.append("    <Resource>")
            lines.append("      <UID>\(uid)</UID>")
            lines.append("      <ID>\(uid)</ID>")
            lines.append("      <Name>\(xmlEscape(res.name))</Name>")
            lines.append("      <Type>\(res.kind == .work ? 1 : 0)</Type>")
            lines.append("      <StandardRate>\(res.hourlyRate)</StandardRate>")
            lines.append("    </Resource>")
        }
        lines.append("  </Resources>")

        lines.append("  <Assignments>")
        for (idx, assign) in project.assignments.enumerated() {
            guard let tUID = taskIndexByID[assign.taskId],
                  let rUID = resourceIndexByID[assign.resourceId] else { continue }
            lines.append("    <Assignment>")
            lines.append("      <UID>\(idx + 1)</UID>")
            lines.append("      <TaskUID>\(tUID)</TaskUID>")
            lines.append("      <ResourceUID>\(rUID)</ResourceUID>")
            lines.append("    </Assignment>")
        }
        lines.append("  </Assignments>")

        lines.append("</Project>")

        let xml = lines.joined(separator: "\n")
        guard let data = xml.data(using: .utf8) else {
            throw ProjectPersistenceError.invalidUTF8
        }
        return data
    }

    private static func mspdiLinkType(_ type: DependencyType) -> Int {
        switch type {
        case .finishToStart: return 1
        case .startToStart: return 3
        case .finishToFinish: return 0
        case .startToFinish: return 2
        }
    }

    private static func xmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}

