//
//  ScheduleEngine.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import Foundation

struct ScheduleEngine {
    static func recalculate(project: inout ProjectModel, calendar: Calendar = .current) {
        let cal = project.calendar
        let projectStart = snapToWorkingDay(project.startDate, workCalendar: cal, calendar: calendar)

        // Indexer les tâches
        var indexById: [UUID: Int] = [:]
        for (idx, t) in project.tasks.enumerated() {
            indexById[t.id] = idx
        }

        // 1. Passe avant (tâches feuilles automatiques)
        var es: [UUID: Date] = [:]
        var ef: [UUID: Date] = [:]

        for idx in project.tasks.indices {
            let task = project.tasks[idx]
            if task.isSummary { continue }

            if task.schedulingMode == .manual {
                let s = calendar.startOfDay(for: task.startDate)
                let f = task.durationDays == 0 ? s : cal.addWorkingDays(task.durationDays, to: s, calendar: calendar)
                es[task.id] = s
                ef[task.id] = f
                continue
            }

            var candidateStart = projectStart
            if task.constraintType == .mustStartOn || task.constraintType == .startNoEarlierThan,
               let cDate = task.constraintDate {
                let snapped = snapToWorkingDay(cDate, workCalendar: cal, calendar: calendar)
                if snapped > candidateStart { candidateStart = snapped }
            }

            let incoming = project.dependencies.filter { $0.successorId == task.id }
            for dep in incoming {
                guard let predEF = ef[dep.predecessorId], let predES = es[dep.predecessorId] else { continue }

                let requiredStart: Date
                switch dep.type {
                case .finishToStart:
                    requiredStart = cal.addWorkingDays(dep.lagDays, to: predEF, calendar: calendar)
                case .startToStart:
                    requiredStart = cal.addWorkingDays(dep.lagDays, to: predES, calendar: calendar)
                case .finishToFinish:
                    let reqFinish = cal.addWorkingDays(dep.lagDays, to: predEF, calendar: calendar)
                    requiredStart = cal.addWorkingDays(-max(0, task.durationDays), to: reqFinish, calendar: calendar)
                case .startToFinish:
                    let baseDate = cal.addWorkingDays(dep.lagDays, to: predES, calendar: calendar)
                    requiredStart = cal.addWorkingDays(-max(0, task.durationDays), to: baseDate, calendar: calendar)
                }
                if requiredStart > candidateStart {
                    candidateStart = requiredStart
                }
            }
            
            candidateStart = snapToWorkingDay(candidateStart, workCalendar: cal, calendar: calendar)
            let dur = max(0, task.durationDays)
            let finish = dur == 0 ? candidateStart : cal.addWorkingDays(dur, to: candidateStart, calendar: calendar)

            es[task.id] = candidateStart
            ef[task.id] = finish
        }

        // 2. Agréger les tâches récapitulatives (WBS)
        updateSummaryTasks(project: &project, es: &es, ef: &ef, calendar: calendar)

        // 3. Passe arrière + marge totale + chemin critique
        let projectFinish = ef.values.max() ?? projectStart
        var ls: [UUID: Date] = [:]
        var lf: [UUID: Date] = [:]

        for idx in project.tasks.indices.reversed() {
            let task = project.tasks[idx]
            if task.isSummary { continue }

            var latestF = projectFinish
            if task.constraintType == .mustFinishOn, let cDate = task.constraintDate {
                latestF = min(latestF, calendar.startOfDay(for: cDate))
            }

            let outgoing = project.dependencies.filter { $0.predecessorId == task.id }
            for dep in outgoing {
                guard let succLS = ls[dep.successorId], let succLF = lf[dep.successorId] else { continue }
                let allowedFinish: Date
                switch dep.type {
                case .finishToStart:
                    allowedFinish = cal.addWorkingDays(-dep.lagDays, to: succLS, calendar: calendar)
                case .startToStart:
                    let sStart = cal.addWorkingDays(-dep.lagDays, to: succLS, calendar: calendar)
                    allowedFinish = cal.addWorkingDays(max(0, task.durationDays), to: sStart, calendar: calendar)
                case .finishToFinish:
                    allowedFinish = cal.addWorkingDays(-dep.lagDays, to: succLF, calendar: calendar)
                case .startToFinish:
                    allowedFinish = cal.addWorkingDays(-dep.lagDays, to: succLF, calendar: calendar)
                }
                if allowedFinish < latestF { latestF = allowedFinish }
            }

            let dur = max(0, task.durationDays)
            let latestS = dur == 0 ? latestF : cal.addWorkingDays(-dur, to: latestF, calendar: calendar)

            lf[task.id] = latestF
            ls[task.id] = latestS

            let taskES = es[task.id] ?? projectStart
            let taskEF = ef[task.id] ?? projectStart
            let slack = cal.workingDaysBetween(start: taskES, end: latestS, calendar: calendar)

            project.tasks[idx].startDate = taskES
            project.tasks[idx].endDate = taskEF
            project.tasks[idx].earlyStart = taskES
            project.tasks[idx].earlyFinish = taskEF
            project.tasks[idx].lateStart = latestS
            project.tasks[idx].lateFinish = latestF
            project.tasks[idx].totalSlackDays = slack
            project.tasks[idx].isCritical = (task.schedulingMode == .automatic) && (slack <= 0)
        }

        // Synchroniser l'affichage des tâches récapitulatives
        for idx in project.tasks.indices where project.tasks[idx].isSummary {
            let id = project.tasks[idx].id
            project.tasks[idx].startDate = es[id] ?? projectStart
            project.tasks[idx].endDate = ef[id] ?? projectStart
            project.tasks[idx].earlyStart = es[id] ?? projectStart
            project.tasks[idx].earlyFinish = ef[id] ?? projectStart
            project.tasks[idx].isCritical = false
        }
    }

    private static func updateSummaryTasks(
        project: inout ProjectModel,
        es: inout [UUID: Date],
        ef: inout [UUID: Date],
        calendar: Calendar
    ) {
        for idx in project.tasks.indices.reversed() {
            let summary = project.tasks[idx]
            guard summary.isSummary else { continue }

            var childIndices: [Int] = []
            for j in (idx + 1)..<project.tasks.count {
                if project.tasks[j].level <= summary.level { break }
                childIndices.append(j)
            }
            guard !childIndices.isEmpty else { continue }

            let starts = childIndices.compactMap { es[project.tasks[$0].id] }
            let finishes = childIndices.compactMap { ef[project.tasks[$0].id] }
            if let minStart = starts.min(), let maxFinish = finishes.max() {
                es[summary.id] = minStart
                ef[summary.id] = maxFinish
                project.tasks[idx].durationDays = project.calendar.workingDaysBetween(start: minStart, end: maxFinish, calendar: calendar)
            }
        }
    }

    private static func snapToWorkingDay(_ date: Date, workCalendar: WorkCalendar, calendar: Calendar) -> Date {
        var d = calendar.startOfDay(for: date)
        while !workCalendar.isWorkingDay(d, calendar: calendar) {
            d = calendar.date(byAdding: .day, value: 1, to: d) ?? d
        }
        return d
    }
}

private extension Date {
    static func + (lhs: Date, rhs: TimeInterval) -> Date { lhs.addingTimeInterval(rhs) }
}

