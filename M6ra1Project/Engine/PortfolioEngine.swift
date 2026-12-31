//
//  PortfolioEngine.swift
//  M6ra1Project
//

import Foundation

struct PortfolioSummary: Equatable {
    let projectCount: Int
    let totalTasks: Int
    let criticalTasks: Int
    let totalBAC: Double
    let totalEV: Double
    let totalAC: Double
}

enum PortfolioEngine {
    static func summarize(projects: [ProjectModel], asOf statusDate: Date = Date()) -> PortfolioSummary {
        var totalTasks = 0
        var criticalTasks = 0
        var totalBAC: Double = 0
        var totalEV: Double = 0
        var totalAC: Double = 0

        for project in projects {
            totalTasks += project.tasks.count
            criticalTasks += project.tasks.filter(\.isCritical).count

            let ev = EarnedValueEngine.compute(project: project, asOf: statusDate)
            totalBAC += ev.budgetAtCompletion
            totalEV += ev.earnedValue
            totalAC += ev.actualCost
        }

        return PortfolioSummary(
            projectCount: projects.count,
            totalTasks: totalTasks,
            criticalTasks: criticalTasks,
            totalBAC: totalBAC,
            totalEV: totalEV,
            totalAC: totalAC
        )
    }
}
