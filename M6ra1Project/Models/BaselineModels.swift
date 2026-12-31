//
//  BaselineModels.swift
//  M6ra1Project
//

import Foundation

struct ProjectBaselineSnapshot: Identifiable, Codable, Hashable, Equatable {
    let id: UUID
    let index: Int
    let capturedAt: Date
    let label: String

    init(
        id: UUID = UUID(),
        index: Int = 0,
        capturedAt: Date = Date(),
        label: String = "Ligne de base"
    ) {
        self.id = id
        self.index = index
        self.capturedAt = capturedAt
        self.label = label
    }
}
