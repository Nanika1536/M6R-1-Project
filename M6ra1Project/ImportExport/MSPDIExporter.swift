//
//  MSPDIExporter.swift
//  M6ra1Project
//

import Foundation

enum MSPDIExportError: Error, LocalizedError {
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "Impossible d'encoder le document XML MSPDI."
        }
    }
}

enum MSPDIExporter {
    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func exportXMLData(project: ProjectModel) throws -> Data {
        let root = XMLElement(name: "Project")
        if let ns = XMLNode.attribute(withName: "xmlns", stringValue: "http://schemas.microsoft.com/project") as? XMLNode {
            root.addAttribute(ns)
        }

        addChild(to: root, name: "Name", value: project.title)
        addChild(to: root, name: "StartDate", value: isoFormatter.string(from: project.startDate))

        // Correspondance UUID -> UID MSPDI
        var taskUIDByID: [UUID: Int] = [:]
        for (index, task) in project.tasks.enumerated() {
            taskUIDByID[task.id] = index + 1
        }

        var resourceUIDByID: [UUID: Int] = [:]
        for (index, res) in project.resources.enumerated() {
            resourceUIDByID[res.id] = index + 1
        }

        // Calendars (WorkCalendar)
        let calendarsEl = XMLElement(name: "Calendars")
        let calEl = XMLElement(name: "Calendar")
        addChild(to: calEl, name: "UID", value: "1")
        addChild(to: calEl, name: "Name", value: "Standard")
        addChild(to: calEl, name: "IsBaseCalendar", value: "1")

        let weekDaysEl = XMLElement(name: "WeekDays")
        for dayType in 1...7 {
            let wdEl = XMLElement(name: "WeekDay")
            addChild(to: wdEl, name: "DayType", value: "\(dayType)")
            let isWorking = project.calendar.workDaysOfWeek.contains(dayType)
            addChild(to: wdEl, name: "DayWorking", value: isWorking ? "1" : "0")
            weekDaysEl.addChild(wdEl)
        }
        calEl.addChild(weekDaysEl)
        calendarsEl.addChild(calEl)
        root.addChild(calendarsEl)

        // Tasks (TaskItem)
        let tasksEl = XMLElement(name: "Tasks")
        for (index, task) in project.tasks.enumerated() {
            let uid = taskUIDByID[task.id] ?? (index + 1)
            let taskEl = XMLElement(name: "Task")
            addChild(to: taskEl, name: "UID", value: "\(uid)")
            addChild(to: taskEl, name: "ID", value: "\(index + 1)")
            addChild(to: taskEl, name: "OutlineNumber", value: task.outlineNumber)
            addChild(to: taskEl, name: "OutlineLevel", value: "\(task.level)")
            addChild(to: taskEl, name: "Name", value: task.name)
            addChild(to: taskEl, name: "Start", value: isoFormatter.string(from: task.startDate))
            addChild(to: taskEl, name: "Finish", value: isoFormatter.string(from: task.endDate))
            addChild(to: taskEl, name: "Duration", value: isoDuration(hours: Double(task.durationDays) * project.calendar.hoursPerDay))
            addChild(to: taskEl, name: "Summary", value: task.isSummary ? "1" : "0")
            addChild(to: taskEl, name: "Milestone", value: task.isMilestone ? "1" : "0")
            addChild(to: taskEl, name: "Manual", value: task.schedulingMode == .manual ? "1" : "0")
            addChild(to: taskEl, name: "PercentComplete", value: "\(Int(task.percentComplete.rounded()))")
            addChild(to: taskEl, name: "ActualCost", value: String(format: "%.2f", task.actualCost))
            if !task.notes.isEmpty {
                addChild(to: taskEl, name: "Notes", value: task.notes)
            }

            let deps = project.dependencies.filter { $0.successorId == task.id }
            for dep in deps {
                guard let predUID = taskUIDByID[dep.predecessorId] else { continue }
                let linkEl = XMLElement(name: "PredecessorLink")
                addChild(to: linkEl, name: "PredecessorUID", value: "\(predUID)")
                addChild(to: linkEl, name: "Type", value: "\(mspdiLinkType(dep.type))")
                addChild(to: linkEl, name: "CrossProject", value: "0")
                let lagTenthsOfMinutes = Int((dep.effectiveLagHours * 600.0).rounded())
                addChild(to: linkEl, name: "LinkLag", value: "\(lagTenthsOfMinutes)")
                addChild(to: linkEl, name: "LagFormat", value: "7")
                taskEl.addChild(linkEl)
            }

            tasksEl.addChild(taskEl)
        }
        root.addChild(tasksEl)

        // Resources (ResourceItem)
        let resourcesEl = XMLElement(name: "Resources")
        for (index, res) in project.resources.enumerated() {
            let uid = resourceUIDByID[res.id] ?? (index + 1)
            let resEl = XMLElement(name: "Resource")
            addChild(to: resEl, name: "UID", value: "\(uid)")
            addChild(to: resEl, name: "ID", value: "\(index + 1)")
            addChild(to: resEl, name: "Name", value: res.name)
            addChild(to: resEl, name: "Type", value: "\(mspdiResourceType(res.kind))")
            addChild(to: resEl, name: "MaxUnits", value: String(format: "%.2f", res.maxUnits))
            addChild(to: resEl, name: "StandardRate", value: String(format: "%.2f", res.hourlyRate))
            resourcesEl.addChild(resEl)
        }
        root.addChild(resourcesEl)

        // Assignments (ResourceAssignment)
        let assignmentsEl = XMLElement(name: "Assignments")
        for (index, assign) in project.assignments.enumerated() {
            guard let taskUID = taskUIDByID[assign.taskId],
                  let resUID = resourceUIDByID[assign.resourceId] else { continue }
            let assEl = XMLElement(name: "Assignment")
            addChild(to: assEl, name: "UID", value: "\(index + 1)")
            addChild(to: assEl, name: "TaskUID", value: "\(taskUID)")
            addChild(to: assEl, name: "ResourceUID", value: "\(resUID)")
            addChild(to: assEl, name: "Units", value: String(format: "%.2f", assign.units))
            addChild(to: assEl, name: "Cost", value: String(format: "%.2f", assign.fixedCost))
            assignmentsEl.addChild(assEl)
        }
        root.addChild(assignmentsEl)

        let doc = XMLDocument(rootElement: root)
        doc.version = "1.0"
        doc.characterEncoding = "UTF-8"
        let data = doc.xmlData(options: [.nodePrettyPrint])
        guard !data.isEmpty else { throw MSPDIExportError.encodingFailed }
        return data
    }

    private static func addChild(to parent: XMLElement, name: String, value: String) {
        parent.addChild(XMLElement(name: name, stringValue: value))
    }

    private static func isoDuration(hours: Double) -> String {
        let clamped = max(0, hours)
        let wholeHours = Int(clamped.rounded(.down))
        let minutes = Int(((clamped - Double(wholeHours)) * 60.0).rounded())
        return "PT\(wholeHours)H\(minutes)M0S"
    }

    private static func mspdiLinkType(_ type: DependencyType) -> Int {
        switch type {
        case .finishToFinish: return 0
        case .finishToStart: return 1
        case .startToFinish: return 2
        case .startToStart: return 3
        }
    }

    private static func mspdiResourceType(_ kind: ResourceKind) -> Int {
        switch kind {
        case .material: return 0
        case .work: return 1
        case .cost: return 2
        }
    }
}
