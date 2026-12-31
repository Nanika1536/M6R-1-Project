//
//  FormulaEngine.swift
//  M6ra1Project
//

import Foundation

enum FormulaEngine {
    static func completionRatio(percentComplete: Double) -> Double {
        min(1.0, max(0.0, percentComplete / 100.0))
    }

    static func estimateAtCompletion(bac: Double, cpi: Double) -> Double {
        cpi > 0 ? (bac / cpi) : bac
    }

    static func varianceAtCompletion(bac: Double, eac: Double) -> Double {
        bac - eac
    }
}
