//
//  EarnedValueEngine.swift
//  M6ra1Project
//

import Foundation

enum EarnedValueEngine {
    static func compute(project: ProjectModel, asOf statusDate: Date = Date()) -> EarnedValueMetrics {
        let resourceRateByID = Dictionary(uniqueKeysWithValues: project.resources.map { ($0.id, $0.hourlyRate) })
        let hoursPerDay = max(1.0, project.calendar.hoursPerDay)

        var assignmentsCostByTask: [UUID: Double] = [:]
        for assign in project.assignments {
            let taskDurationDays = Double(project.tasks.first(where: { $0.id == assign.taskId })?.durationDays ?? 0)
            let rate = resourceRateByID[assign.resourceId] ?? 0
            let laborCost = taskDurationDays * hoursPerDay * assign.units * rate
            assignmentsCostByTask[assign.taskId, default: 0] += laborCost + assign.fixedCost
        }

        var bac: Double = 0
        var pv: Double = 0
        var ev: Double = 0
        var ac: Double = 0

        for task in project.tasks where !task.isSummary {
            let plannedTaskCost = task.baseline?.plannedCost ?? assignmentsCostByTask[task.id] ?? 0
            let clampedPercent = min(100.0, max(0.0, task.percentComplete)) / 100.0

            bac += plannedTaskCost
            ev += plannedTaskCost * clampedPercent
            ac += task.actualCost

            let startRef = task.baseline?.startDate ?? task.startDate
            let endRef = task.baseline?.endDate ?? task.endDate

            if statusDate >= endRef {
                pv += plannedTaskCost
            } else if statusDate > startRef, endRef > startRef {
                let ratio = min(1.0, max(0.0, statusDate.timeIntervalSince(startRef) / endRef.timeIntervalSince(startRef)))
                pv += plannedTaskCost * ratio
            }
        }

        let cpi = ac > 0 ? (ev / ac) : (ev > 0 ? 1.0 : 0.0)
        let spi = pv > 0 ? (ev / pv) : (ev > 0 ? 1.0 : 0.0)
        let eac = cpi > 0 ? (bac / cpi) : bac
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
}
