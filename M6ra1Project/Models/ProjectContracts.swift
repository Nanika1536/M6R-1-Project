//
//  ProjectContracts.swift
//  M6ra1Project
//

import Foundation

protocol ProjectScheduling {
    static func recalculate(project: inout ProjectModel)
}

protocol ProjectEarnedValueComputing {
    static func compute(project: ProjectModel, asOf statusDate: Date) -> EarnedValueMetrics
}
