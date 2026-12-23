//
//  EarnedValueEngine.swift.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import Foundation

struct EarnedValueEngine {
    static func plannedCost(for task: TaskItem, project: ProjectModel) -> Double {
        if let base = task.baseline { return base.plannedCost }
        let cal = project.calendar
        let days = Double(max(1, cal.workingDaysBetween(start: task.startDate, end: task.endDate)))
        let assignments = project.assignments.filter { $0.taskId == task.id }
        var total = 0.0
        for a in assignments {
            guard let res = project.resources.first(where: { $0.id == a.resourceId }) else { continue }
            switch res.kind {
            case .work:
                total += days * cal.hoursPerDay * a.units * res.hourlyRate + a.fixedCost
            case .material, .cost:
                total += a.fixedCost > 0 ? a.fixedCost : res.hourlyRate
            }
        }
        return total
    }

    static func evaluate(project: ProjectModel, asOf date: Date = Date()) -> EarnedValueMetrics {
        let cal = project.calendar
        var bac = 0.0
        var pv = 0.0
        var ev = 0.0
        var ac = 0.0

        for task in project.tasks where !task.isSummary {
            let taskBAC = plannedCost(for: task, project: project)
            bac += taskBAC
            ac += task.actualCost
            ev += taskBAC * (task.percentComplete / 100.0)

            if date >= task.endDate {
                pv += taskBAC
            } else if date > task.startDate {
                let total = max(1, cal.workingDaysBetween(start: task.startDate, end: task.endDate))
                let elapsed = max(0, cal.workingDaysBetween(start: task.startDate, end: date))
                pv += taskBAC * (Double(elapsed) / Double(total))
            }
        }

        let cpi = ac > 0 ? ev / ac : 1.0
        let spi = pv > 0 ? ev / pv : 1.0
        let eac = cpi > 0 ? bac / cpi : bac
        let vac = bac - eac

        return EarnedValueMetrics(
            plannedValue: pv,
            earnedValue: ev,
            actualCost: ac,
            cpi: cpi,
            spi: spi,
            budgetAtCompletion: bac,
            estimateAtCompletion: eac,
            varianceAtCompletion: vac
        )
    }

    /// Charge (%) d'une ressource sur un intervalle [start, end)
    static func utilization(resourceId: UUID, from start: Date, to end: Date, in project: ProjectModel) -> Double {
        let activeAssignments = project.assignments.filter { a in
            guard a.resourceId == resourceId,
                  let task = project.tasks.first(where: { $0.id == a.taskId && !$0.isSummary }) else { return false }
            return task.startDate < end && task.endDate > start
        }
        return activeAssignments.reduce(0.0) { $0 + $1.units }
    }
}

