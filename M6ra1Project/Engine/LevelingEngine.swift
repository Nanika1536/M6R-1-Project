//
//  LevelingEngine.swift
//  M6ra1Project
//

import Foundation

struct LevelingResult: Equatable, Hashable {
    let leveledRows: [ResourceAllocationRow]
    let shiftedEventsCount: Int
    let remainingOverloadCount: Int
}

enum LevelingEngine {
    /// Lisse les surcharges en reportant l'excédent (> capacityPercent) sur les périodes suivantes disponibles.
    static func level(rows: [ResourceAllocationRow]) -> LevelingResult {
        var resultRows: [ResourceAllocationRow] = []
        resultRows.reserveCapacity(rows.count)
        var shiftedEvents = 0

        for row in rows {
            var loads = row.loads
            let capacity = max(1.0, row.capacityPercent)

            for index in loads.indices {
                let current = loads[index].loadPercent
                guard current > capacity + 0.0001 else { continue }

                var excess = current - capacity
                loads[index].loadPercent = capacity
                shiftedEvents += 1

                var nextIndex = index + 1
                while excess > 0.0001 && nextIndex < loads.count {
                    let available = max(0.0, capacity - loads[nextIndex].loadPercent)
                    if available > 0.0001 {
                        let moved = min(excess, available)
                        loads[nextIndex].loadPercent += moved
                        excess -= moved
                    }
                    nextIndex += 1
                }
            }

            var updatedRow = row
            updatedRow.loads = loads
            resultRows.append(updatedRow)
        }

        let remainingOverloads = resultRows.reduce(0) { partial, row in
            partial + row.loads.filter { $0.loadPercent > row.capacityPercent + 0.0001 }.count
        }

        return LevelingResult(
            leveledRows: resultRows,
            shiftedEventsCount: shiftedEvents,
            remainingOverloadCount: remainingOverloads
        )
    }
}
