//
//  ResourceLevelingEngine.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import Foundation

struct ResourceLoadSummary: Identifiable {
    let id: UUID
    let resourceName: String
    let kind: ResourceKind
    let maxUnits: Double
    let peakUnits: Double
    let totalWorkDays: Double
    let estimatedCost: Double

    var isOverallocated: Bool {
        kind == .work && peakUnits > maxUnits + 0.001
    }
}

struct ResourceLevelingReport {
    let summaries: [ResourceLoadSummary]
    let shiftedTasksCount: Int
    let overloadedResourcesCount: Int
}

enum ResourceLevelingEngine {
    static func defaultMaxUnits(for kind: ResourceKind) -> Double {
        switch kind {
        case .work: return 1.0
        case .material, .cost: return 100.0
        }
    }

    static func assignmentUnits(for assignment: ResourceAssignment) -> Double {
        // Si tu ajoutes plus tard un champ `units: Double` sur ResourceAssignment,
        // remplace cette valeur par assignment.units.
        return 1.0
    }

    static func computeLoad(project: ProjectModel) -> [ResourceLoadSummary] {
        let cal = Calendar.current
        let assignmentsByResource = Dictionary(grouping: project.assignments, by: \.resourceId)
        let tasksByID = Dictionary(uniqueKeysWithValues: project.tasks.map { ($0.id, $0) })

        return project.resources.map { resource in
            let maxUnits = defaultMaxUnits(for: resource.kind)
            let resAssignments = assignmentsByResource[resource.id] ?? []

            var dayLoad: [Date: Double] = [:]
            var totalWorkDays: Double = 0
            var estimatedCost: Double = 0

            for assignment in resAssignments {
                guard let task = tasksByID[assignment.taskId] else { continue }
                let units = assignmentUnits(for: assignment)
                let duration = max(1, task.durationDays)
                let startDay = cal.startOfDay(for: task.startDate)

                for offset in 0..<duration {
                    let day = cal.date(byAdding: .day, value: offset, to: startDay) ?? startDay
                    dayLoad[day, default: 0] += units
                }

                switch resource.kind {
                case .work:
                    totalWorkDays += Double(duration) * units
                    estimatedCost += Double(duration) * 8.0 * resource.hourlyRate * units
                case .material:
                    totalWorkDays += Double(duration)
                    estimatedCost += resource.hourlyRate * units
                case .cost:
                    estimatedCost += resource.hourlyRate
                }
            }

            let peakUnits = dayLoad.values.max() ?? 0
            return ResourceLoadSummary(
                id: resource.id,
                resourceName: resource.name,
                kind: resource.kind,
                maxUnits: maxUnits,
                peakUnits: peakUnits,
                totalWorkDays: totalWorkDays,
                estimatedCost: estimatedCost
            )
        }
    }

    @discardableResult
    static func levelAll(project: inout ProjectModel, maxPasses: Int = 25) -> ResourceLevelingReport {
        let cal = Calendar.current
        var shiftedIDs: Set<UUID> = []

        let taskOrder: [UUID: Int] = Dictionary(
            uniqueKeysWithValues: project.tasks.enumerated().map { ($0.element.id, $0.offset) }
        )

        for _ in 0..<maxPasses {
            let summaries = Dictionary(uniqueKeysWithValues: computeLoad(project: project).map { ($0.id, $0) })
            let overloadedIDs = Set(summaries.values.filter(\.isOverallocated).map(\.id))
            guard !overloadedIDs.isEmpty else { break }

            let taskIndexByID = Dictionary(uniqueKeysWithValues: project.tasks.enumerated().map { ($0.element.id, $0.offset) })
            var dayAssignments: [Date: [UUID: Double]] = [:]

            for assignment in project.assignments where overloadedIDs.contains(assignment.resourceId) {
                guard let task = project.tasks.first(where: { $0.id == assignment.taskId }) else { continue }
                let duration = max(1, task.durationDays)
                let startDay = cal.startOfDay(for: task.startDate)
                let units = assignmentUnits(for: assignment)

                for offset in 0..<duration {
                    let day = cal.date(byAdding: .day, value: offset, to: startDay) ?? startDay
                    dayAssignments[day, default: [:]][task.id, default: 0] += units
                }
            }

            var conflictCandidate: (day: Date, taskID: UUID)? = nil
            for day in dayAssignments.keys.sorted() {
                let perTask = dayAssignments[day] ?? [:]
                let totalDayUnits = perTask.values.reduce(0, +)
                let cap = 1.0
                if totalDayUnits > cap + 0.001 {
                    let candidateID = perTask.keys.max { lhs, rhs in
                        let lTask = taskIndexByID[lhs].map { project.tasks[$0] }
                        let rTask = taskIndexByID[rhs].map { project.tasks[$0] }
                        let lSlack = lTask?.totalSlackDays ?? 0
                        let rSlack = rTask?.totalSlackDays ?? 0
                        if lSlack != rSlack { return lSlack < rSlack }
                        return (taskOrder[lhs] ?? 0) < (taskOrder[rhs] ?? 0)
                    }
                    if let candidateID {
                        conflictCandidate = (day, candidateID)
                        break
                    }
                }
            }

            guard let candidate = conflictCandidate,
                  let idx = taskIndexByID[candidate.taskID] else {
                break
            }

            project.tasks[idx].startDate = cal.date(byAdding: .day, value: 1, to: project.tasks[idx].startDate)
                ?? project.tasks[idx].startDate
            shiftedIDs.insert(candidate.taskID)
            ScheduleEngine.recalculate(project: &project)
        }

        let finalSummaries = computeLoad(project: project)
        return ResourceLevelingReport(
            summaries: finalSummaries,
            shiftedTasksCount: shiftedIDs.count,
            overloadedResourcesCount: finalSummaries.filter(\.isOverallocated).count
        )
    }

    static func clearLevelingDelays(project: inout ProjectModel) {
        let cal = Calendar.current
        let projectStart = cal.startOfDay(for: project.startDate)
        let predecessorsBySuccessor = Dictionary(grouping: project.dependencies, by: \.successorId)

        for i in project.tasks.indices {
            let taskID = project.tasks[i].id
            let preds = predecessorsBySuccessor[taskID] ?? []
            let latestPredEnd = preds.compactMap { dep in
                project.tasks.first(where: { $0.id == dep.predecessorId })?.endDate
            }.max()

            let targetStart = max(projectStart, latestPredEnd.map { cal.startOfDay(for: $0) } ?? projectStart)
            if project.tasks[i].startDate > targetStart {
                project.tasks[i].startDate = targetStart
            }
        }
        ScheduleEngine.recalculate(project: &project)
    }
}
