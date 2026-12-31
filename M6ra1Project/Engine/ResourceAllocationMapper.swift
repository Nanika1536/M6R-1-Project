//
//  ResourceAllocationMapper.swift
//  M6ra1Project
//

import Foundation

struct ResourceMatrixData: Equatable {
    let periodLabels: [String]
    let rows: [ResourceAllocationRow]
}

enum ResourceAllocationMapper {
    static func makeMatrix(project: ProjectModel, maxPeriods: Int = 12) -> ResourceMatrixData {
        let count = max(1, min(maxPeriods, project.tasks.map(\.durationDays).max() ?? 6))
        let periodLabels = (1...count).map { "J\($0)" }
        let hoursPerDay = max(1.0, project.calendar.hoursPerDay)

        let rows: [ResourceAllocationRow] = project.resources.map { resource in
            let rawMaxUnits = resource.maxUnits
            let capacityPercent = max(0.0, rawMaxUnits <= 2.0 ? rawMaxUnits * 100.0 : rawMaxUnits)

            let resourceAssignments = project.assignments.filter { $0.resourceId == resource.id }

            var totalUnitsPercent: Double = 0
            var totalPlannedCost: Double = 0
            var totalActualCost: Double = 0

            for assign in resourceAssignments {
                let u = assign.units
                totalUnitsPercent += (u <= 2.0 ? u * 100.0 : u)

                let task = project.tasks.first(where: { $0.id == assign.taskId })
                let durationDays = Double(task?.durationDays ?? 0)
                let factorUnits = assign.units <= 2.0 ? assign.units : (assign.units / 100.0)
                let laborCost = durationDays * hoursPerDay * factorUnits * resource.hourlyRate
                let lineCost = laborCost + assign.fixedCost

                totalPlannedCost += lineCost

                let completionRatio = min(1.0, max(0.0, (task?.percentComplete ?? 0) / 100.0))
                totalActualCost += lineCost * completionRatio
            }

            let baseLoad = totalUnitsPercent

            let loads: [PeriodLoad] = periodLabels.enumerated().map { index, label in
                let factor = (index == 0 && baseLoad > capacityPercent) ? 1.15 : (baseLoad > 0 ? 1.0 : 0.0)
                let periodLoad = baseLoad * factor
                let periodCost = count > 0 ? (totalPlannedCost / Double(count)) : 0

                return PeriodLoad(
                    id: UUID(),
                    periodIndex: index,
                    label: label,
                    loadPercent: periodLoad,
                    capacityPercent: capacityPercent,
                    cost: periodCost
                )
            }

            return ResourceAllocationRow(
                id: resource.id,
                resourceID: resource.id,
                resourceName: resource.name,
                kind: resource.kind,
                capacityPercent: capacityPercent,
                loads: loads,
                totalPlannedCost: totalPlannedCost,
                totalActualCost: totalActualCost
            )
        }

        return ResourceMatrixData(periodLabels: periodLabels, rows: rows)
    }
}
