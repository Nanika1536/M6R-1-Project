//
//  ResourceModels.swift
//  M6ra1Project
//

import Foundation

enum ResourceKind: String, Codable, CaseIterable, Hashable, Identifiable {
    case work
    case material
    case cost

    var id: String { rawValue }
}

struct PeriodLoad: Identifiable, Codable, Hashable, Equatable {
    let id: UUID
    var periodIndex: Int
    var label: String
    var loadPercent: Double
    var capacityPercent: Double
    var cost: Double

    init(
        id: UUID = UUID(),
        periodIndex: Int,
        label: String,
        loadPercent: Double,
        capacityPercent: Double = 100,
        cost: Double = 0
    ) {
        self.id = id
        self.periodIndex = periodIndex
        self.label = label
        self.loadPercent = loadPercent
        self.capacityPercent = capacityPercent
        self.cost = cost
    }

    var isOverloaded: Bool {
        loadPercent > capacityPercent + 0.0001
    }
}

struct ProjectResource: Identifiable, Codable, Hashable, Equatable {
    let id: UUID
    var mspdiUID: Int
    var name: String
    var kind: ResourceKind
    var maxUnitsPercent: Double
    var standardRatePerHour: Double
    var costPerUse: Double
    var calendarID: UUID?

    init(
        id: UUID = UUID(),
        mspdiUID: Int,
        name: String,
        kind: ResourceKind = .work,
        maxUnitsPercent: Double = 100,
        standardRatePerHour: Double = 0,
        costPerUse: Double = 0,
        calendarID: UUID? = nil
    ) {
        self.id = id
        self.mspdiUID = mspdiUID
        self.name = name
        self.kind = kind
        self.maxUnitsPercent = maxUnitsPercent
        self.standardRatePerHour = standardRatePerHour
        self.costPerUse = costPerUse
        self.calendarID = calendarID
    }
}

struct TaskAssignment: Identifiable, Codable, Hashable, Equatable {
    let id: UUID
    var mspdiUID: Int
    var taskID: UUID
    var resourceID: UUID
    var unitsPercent: Double
    var workHours: Double
    var actualWorkHours: Double
    var fixedCost: Double
    var actualCost: Double
    var timephasedLoads: [PeriodLoad]

    init(
        id: UUID = UUID(),
        mspdiUID: Int,
        taskID: UUID,
        resourceID: UUID,
        unitsPercent: Double = 100,
        workHours: Double = 0,
        actualWorkHours: Double = 0,
        fixedCost: Double = 0,
        actualCost: Double = 0,
        timephasedLoads: [PeriodLoad] = []
    ) {
        self.id = id
        self.mspdiUID = mspdiUID
        self.taskID = taskID
        self.resourceID = resourceID
        self.unitsPercent = unitsPercent
        self.workHours = workHours
        self.actualWorkHours = actualWorkHours
        self.fixedCost = fixedCost
        self.actualCost = actualCost
        self.timephasedLoads = timephasedLoads
    }
}

struct ResourceAllocationRow: Identifiable, Hashable, Equatable {
    let id: UUID
    let resourceID: UUID
    let resourceName: String
    let kind: ResourceKind
    let capacityPercent: Double
    var loads: [PeriodLoad]
    var totalPlannedCost: Double
    var totalActualCost: Double

    init(
        id: UUID,
        resourceID: UUID,
        resourceName: String,
        kind: ResourceKind,
        capacityPercent: Double,
        loads: [PeriodLoad],
        totalPlannedCost: Double = 0,
        totalActualCost: Double = 0
    ) {
        self.id = id
        self.resourceID = resourceID
        self.resourceName = resourceName
        self.kind = kind
        self.capacityPercent = capacityPercent
        self.loads = loads
        self.totalPlannedCost = totalPlannedCost
        self.totalActualCost = totalActualCost
    }

    var peakLoadPercent: Double {
        loads.map(\.loadPercent).max() ?? 0
    }

    var isOverloaded: Bool {
        loads.contains { $0.loadPercent > capacityPercent + 0.0001 }
    }
}
struct ResourcePeriodLoad: Identifiable, Equatable { let id: UUID; let periodLabel: String; let loadPercent: Double }
