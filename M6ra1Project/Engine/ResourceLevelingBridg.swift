//
//  ResourceLevelingBridge.swift
//  M6ra1Project
//

import Foundation

struct LevelingPreview: Equatable, Hashable {
    let result: LevelingResult
    let overloadedBefore: Int
    let overloadedAfter: Int

    var deltaOverloads: Int {
        overloadedAfter - overloadedBefore
    }
}

enum ResourceLevelingBridge {
    static func preview(rows: [ResourceAllocationRow]) -> LevelingPreview {
        let before = countOverloads(in: rows)
        let leveled = LevelingEngine.level(rows: rows)
        let after = countOverloads(in: leveled.leveledRows)
        return LevelingPreview(
            result: leveled,
            overloadedBefore: before,
            overloadedAfter: after
        )
    }

    static func apply(
        rows: [ResourceAllocationRow],
        to assignments: inout [TaskAssignment]
    ) -> LevelingResult {
        let leveled = LevelingEngine.level(rows: rows)
        let leveledByResource = Dictionary(
            uniqueKeysWithValues: leveled.leveledRows.map { ($0.resourceID, $0) }
        )

        for idx in assignments.indices {
            let resourceID = assignments[idx].resourceID
            guard let leveledRow = leveledByResource[resourceID] else { continue }

            for periodIdx in assignments[idx].timephasedLoads.indices {
                let pIndex = assignments[idx].timephasedLoads[periodIdx].periodIndex
                if let leveledPeriod = leveledRow.loads.first(where: { $0.periodIndex == pIndex }) {
                    let capped = min(
                        assignments[idx].timephasedLoads[periodIdx].loadPercent,
                        leveledPeriod.loadPercent
                    )
                    assignments[idx].timephasedLoads[periodIdx].loadPercent = max(0, capped)
                }
            }
        }

        return leveled
    }

    private static func countOverloads(in rows: [ResourceAllocationRow]) -> Int {
        rows.reduce(0) { partial, row in
            partial + row.loads.filter { $0.loadPercent > row.capacityPercent + 0.0001 }.count
        }
    }
}
