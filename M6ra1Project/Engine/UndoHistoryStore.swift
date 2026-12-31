//
//  UndoHistoryStore.swift
//  M6ra1Project
//

import Foundation

struct UndoHistoryStore {
    private(set) var stack: [ProjectModel] = []
    let maxDepth: Int

    init(maxDepth: Int = 30) {
        self.maxDepth = max(1, maxDepth)
    }

    var canUndo: Bool { !stack.isEmpty }

    mutating func push(_ snapshot: ProjectModel) {
        stack.append(snapshot)
        if stack.count > maxDepth {
            stack.removeFirst(stack.count - maxDepth)
        }
    }

    mutating func pop() -> ProjectModel? {
        stack.popLast()
    }

    mutating func clear() {
        stack.removeAll()
    }
}
