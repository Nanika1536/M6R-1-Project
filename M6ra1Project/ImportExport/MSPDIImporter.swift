//
//  MSPDIImporter.swift
//  M6ra1Project
//

import Foundation

enum MSPDIImportError: Error, LocalizedError {
    case invalidXML
    case missingProjectRoot

    var errorDescription: String? {
        switch self {
        case .invalidXML:
            return "Le fichier XML MSPDI est invalide ou illisible."
        case .missingProjectRoot:
            return "Balise racine <Project> introuvable dans le XML MSPDI."
        }
    }
}

enum MSPDIImporter {
    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let fallbackISOFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func importProject(from data: Data) throws -> ProjectModel {
        let doc: XMLDocument
        do {
            doc = try XMLDocument(data: data, options: [])
        } catch {
            throw MSPDIImportError.invalidXML
        }

        guard let root = doc.rootElement(), root.name == "Project" else {
            throw MSPDIImportError.missingProjectRoot
        }

        let title = firstText(in: root, named: "Name") ?? "Projet importé MSPDI"
        let projectStart = parseDate(firstText(in: root, named: "StartDate")) ?? Date()

        // Calendrier
        var calendar = WorkCalendar()
        if let calEl = firstElement(in: root, named: "Calendar") {
            var workingDays: Set<Int> = []
            for wdEl in elements(in: calEl, named: "WeekDay") {
                if let dayTypeStr = firstText(in: wdEl, named: "DayType"),
                   let dayType = Int(dayTypeStr),
                   let workingStr = firstText(in: wdEl, named: "DayWorking"),
                   workingStr == "1" {
                    workingDays.insert(dayType)
                }
            }
            if !workingDays.isEmpty {
                calendar.workDaysOfWeek = workingDays
            }
        }

        // Ressources
        var resources: [ResourceItem] = []
        var resourceIDByUID: [Int: UUID] = [:]
        if let resourcesEl = firstElement(in: root, named: "Resources") {
            for resEl in elements(in: resourcesEl, named: "Resource") {
                let uid = Int(firstText(in: resEl, named: "UID") ?? "") ?? (resources.count + 1)
                let name = firstText(in: resEl, named: "Name") ?? "Ressource \(uid)"
                let typeInt = Int(firstText(in: resEl, named: "Type") ?? "1") ?? 1
                let kind: ResourceKind = (typeInt == 0) ? .material : ((typeInt == 2) ? .cost : .work)
                let maxUnits = Double(firstText(in: resEl, named: "MaxUnits") ?? "1.0") ?? 1.0
                let rate = Double(firstText(in: resEl, named: "StandardRate") ?? "0") ?? 0

                let item = ResourceItem(
                    name: name,
                    kind: kind,
                    hourlyRate: rate,
                    maxUnits: maxUnits
                )
                resources.append(item)
                resourceIDByUID[uid] = item.id
            }
        }

        // Tâches + liens bruts
        struct RawLink {
            let successorID: UUID
            let predecessorUID: Int
            let type: DependencyType
            let lagHours: Double
        }

        var tasks: [TaskItem] = []
        var taskIDByUID: [Int: UUID] = [:]
        var rawLinks: [RawLink] = []

        if let tasksEl = firstElement(in: root, named: "Tasks") {
            for (idx, taskEl) in elements(in: tasksEl, named: "Task").enumerated() {
                let uid = Int(firstText(in: taskEl, named: "UID") ?? "") ?? (idx + 1)
                let name = firstText(in: taskEl, named: "Name") ?? "Tâche \(uid)"
                let outline = firstText(in: taskEl, named: "OutlineNumber") ?? "\(idx + 1)"
                let level = Int(firstText(in: taskEl, named: "OutlineLevel") ?? "1") ?? 1
                let isSummary = (firstText(in: taskEl, named: "Summary") ?? "0") == "1"
                let isManual = (firstText(in: taskEl, named: "Manual") ?? "0") == "1"
                let percent = Double(firstText(in: taskEl, named: "PercentComplete") ?? "0") ?? 0
                let actualCost = Double(firstText(in: taskEl, named: "ActualCost") ?? "0") ?? 0
                let notes = firstText(in: taskEl, named: "Notes") ?? ""

                let start = parseDate(firstText(in: taskEl, named: "Start")) ?? projectStart
                let finish = parseDate(firstText(in: taskEl, named: "Finish")) ?? start
                let durationHours = parseISODurationHours(firstText(in: taskEl, named: "Duration"))
                let durationDays = max(0, Int((durationHours / max(1.0, calendar.hoursPerDay)).rounded()))

                let item = TaskItem(
                    outlineNumber: outline,
                    level: level,
                    name: name,
                    durationDays: durationDays,
                    isSummary: isSummary,
                    schedulingMode: isManual ? .manual : .automatic,
                    percentComplete: percent,
                    actualCost: actualCost,
                    notes: notes,
                    startDate: start,
                    endDate: finish,
                    earlyStart: start,
                    earlyFinish: finish
                )
                tasks.append(item)
                taskIDByUID[uid] = item.id

                for linkEl in elements(in: taskEl, named: "PredecessorLink") {
                    guard let predUIDStr = firstText(in: linkEl, named: "PredecessorUID"),
                          let predUID = Int(predUIDStr) else { continue }
                    let typeInt = Int(firstText(in: linkEl, named: "Type") ?? "1") ?? 1
                    let depType = mspdiDependencyType(typeInt)
                    let lagTenths = Double(firstText(in: linkEl, named: "LinkLag") ?? "0") ?? 0
                    let lagHours = lagTenths / 600.0
                    rawLinks.append(RawLink(successorID: item.id, predecessorUID: predUID, type: depType, lagHours: lagHours))
                }
            }
        }

        let dependencies: [TaskDependency] = rawLinks.compactMap { raw in
            guard let predID = taskIDByUID[raw.predecessorUID] else { return nil }
            return TaskDependency(
                predecessorId: predID,
                successorId: raw.successorID,
                type: raw.type,
                lagDays: 0,
                lagHours: raw.lagHours
            )
        }

        // Affectations
        var assignments: [ResourceAssignment] = []
        if let assignmentsEl = firstElement(in: root, named: "Assignments") {
            for assEl in elements(in: assignmentsEl, named: "Assignment") {
                guard let taskUIDStr = firstText(in: assEl, named: "TaskUID"),
                      let taskUID = Int(taskUIDStr),
                      let taskID = taskIDByUID[taskUID],
                      let resUIDStr = firstText(in: assEl, named: "ResourceUID"),
                      let resUID = Int(resUIDStr),
                      let resID = resourceIDByUID[resUID] else { continue }
                let units = Double(firstText(in: assEl, named: "Units") ?? "1.0") ?? 1.0
                let cost = Double(firstText(in: assEl, named: "Cost") ?? "0") ?? 0
                assignments.append(
                    ResourceAssignment(taskId: taskID, resourceId: resID, units: units, fixedCost: cost)
                )
            }
        }

        return ProjectModel(
            title: title,
            startDate: projectStart,
            calendar: calendar,
            tasks: tasks,
            dependencies: dependencies,
            resources: resources,
            assignments: assignments
        )
    }

    private static func firstElement(in parent: XMLElement, named name: String) -> XMLElement? {
        if let direct = parent.elements(forName: name).first { return direct }
        for child in parent.children ?? [] {
            if let el = child as? XMLElement, let found = firstElement(in: el, named: name) {
                return found
            }
        }
        return nil
    }

    private static func elements(in parent: XMLElement, named name: String) -> [XMLElement] {
        let direct = parent.elements(forName: name)
        if !direct.isEmpty { return direct }
        return (parent.children ?? []).compactMap { $0 as? XMLElement }.flatMap { elements(in: $0, named: name) }
    }

    private static func firstText(in parent: XMLElement, named name: String) -> String? {
        firstElement(in: parent, named: name)?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseDate(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        return isoFormatter.date(from: value) ?? fallbackISOFormatter.date(from: value)
    }

    private static func parseISODurationHours(_ value: String?) -> Double {
        guard let value, value.hasPrefix("PT") else { return 0 }
        let body = value.dropFirst(2)
        var hours: Double = 0
        var minutes: Double = 0
        var num = ""
        for ch in body {
            if ch.isNumber || ch == "." || ch == "-" {
                num.append(ch)
            } else if ch == "H" {
                hours = Double(num) ?? 0
                num = ""
            } else if ch == "M" {
                minutes = Double(num) ?? 0
                num = ""
            } else {
                num = ""
            }
        }
        return hours + (minutes / 60.0)
    }

    private static func mspdiDependencyType(_ code: Int) -> DependencyType {
        switch code {
        case 0: return .finishToFinish
        case 2: return .startToFinish
        case 3: return .startToStart
        default: return .finishToStart
        }
    }
}
