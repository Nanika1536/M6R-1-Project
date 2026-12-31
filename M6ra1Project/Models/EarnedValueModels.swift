//
//  EarnedValueModels.swift
//  M6ra1Project
//

import Foundation

struct EarnedValueSnapshot: Identifiable {
    let id: UUID
    let asOf: Date
    let metrics: EarnedValueMetrics

    init(
        id: UUID = UUID(),
        asOf: Date = Date(),
        metrics: EarnedValueMetrics
    ) {
        self.id = id
        self.asOf = asOf
        self.metrics = metrics
    }

    var costVariance: Double { metrics.earnedValue - metrics.actualCost }
    var scheduleVariance: Double { metrics.earnedValue - metrics.plannedValue }
}
