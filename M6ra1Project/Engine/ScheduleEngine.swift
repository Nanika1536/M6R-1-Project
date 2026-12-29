//
//  ScheduleEngine.swift
//  M6ra1Project
//

import Foundation

struct ScheduleTaskInput: Identifiable, Hashable {
    let id: UUID
    var name: String
    var durationHours: Double
    var calendarID: UUID?
    var isSummary: Bool = false
    var isManual: Bool = false
    var manualStart: Date? = nil
    var manualFinish: Date? = nil
    var predecessors: [TaskDependency] = []

    static func == (lhs: ScheduleTaskInput, rhs: ScheduleTaskInput) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.durationHours == rhs.durationHours &&
        lhs.calendarID == rhs.calendarID &&
        lhs.isSummary == rhs.isSummary &&
        lhs.isManual == rhs.isManual &&
        lhs.manualStart == rhs.manualStart &&
        lhs.manualFinish == rhs.manualFinish
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(name)
        hasher.combine(durationHours)
        hasher.combine(calendarID)
        hasher.combine(isSummary)
        hasher.combine(isManual)
        hasher.combine(manualStart)
        hasher.combine(manualFinish)
    }
}

struct ScheduleTaskResult: Identifiable, Hashable {
    let id: UUID
    var earlyStart: Date
    var earlyFinish: Date
    var lateStart: Date
    var lateFinish: Date
    var totalSlackHours: Double
    var isCritical: Bool
}

struct ScheduleResult: Hashable {
    var tasks: [UUID: ScheduleTaskResult]
    var projectStart: Date
    var projectFinish: Date
    var hasCycle: Bool
}

enum ScheduleEngine {
    static func recalculate(
        projectStart: Date,
        tasks: [ScheduleTaskInput],
        calendars: [ProjectCalendar],
        calendar: Calendar = .current
    ) -> ScheduleResult {
        guard !tasks.isEmpty else {
            return ScheduleResult(
                tasks: [:],
                projectStart: projectStart,
                projectFinish: projectStart,
                hasCycle: false
            )
        }

        let calendarByID = Dictionary(uniqueKeysWithValues: calendars.map { ($0.id, $0) })
        let defaultCalendar = calendars.first ?? ProjectCalendar()
        let taskByID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })

        let (orderedIDs, hasCycle) = topologicalSort(tasks: tasks)

        var earlyStartMap: [UUID: Date] = [:]
        var earlyFinishMap: [UUID: Date] = [:]

        for taskID in orderedIDs {
            guard let task = taskByID[taskID] else { continue }
            let cal = task.calendarID.flatMap { calendarByID[$0] } ?? defaultCalendar

            if task.isManual, let mStart = task.manualStart {
                let start = snapToWorkingTime(date: mStart, projectCalendar: cal, calendar: calendar)
                let finish = task.manualFinish ?? addWorkingHours(
                    from: start,
                    hours: task.durationHours,
                    projectCalendar: cal,
                    calendar: calendar
                )
                earlyStartMap[taskID] = start
                earlyFinishMap[taskID] = max(start, finish)
                continue
            }

            var candidateStart = snapToWorkingTime(date: projectStart, projectCalendar: cal, calendar: calendar)

            for dep in task.predecessors {
                let predID = dep.predecessorId
                guard let predStart = earlyStartMap[predID],
                      let predFinish = earlyFinishMap[predID] else { continue }

                let lagHours = Double(dep.lagHours)
                let lagSeconds = TimeInterval(lagHours * 3600.0)
                let requiredDate: Date

                switch dep.type {
                case .finishToStart:
                    requiredDate = predFinish.addingTimeInterval(lagSeconds)
                case .startToStart:
                    requiredDate = predStart.addingTimeInterval(lagSeconds)
                case .finishToFinish:
                    let targetFinish = predFinish.addingTimeInterval(lagSeconds)
                    requiredDate = subtractWorkingHours(
                        from: targetFinish,
                        hours: task.durationHours,
                        projectCalendar: cal,
                        calendar: calendar
                    )
                case .startToFinish:
                    let targetFinish = predStart.addingTimeInterval(lagSeconds)
                    requiredDate = subtractWorkingHours(
                        from: targetFinish,
                        hours: task.durationHours,
                        projectCalendar: cal,
                        calendar: calendar
                    )
                }

                let snapped = snapToWorkingTime(date: requiredDate, projectCalendar: cal, calendar: calendar)
                if snapped > candidateStart {
                    candidateStart = snapped
                }
            }

            let finish = addWorkingHours(
                from: candidateStart,
                hours: task.durationHours,
                projectCalendar: cal,
                calendar: calendar
            )
            earlyStartMap[taskID] = candidateStart
            earlyFinishMap[taskID] = finish
        }

        let projectFinish = earlyFinishMap.values.max() ?? projectStart

        var successors: [UUID: [(successorID: UUID, dep: TaskDependency)]] = [:]
        for task in tasks {
            for dep in task.predecessors {
                successors[dep.predecessorId, default: []].append((task.id, dep))
            }
        }

        var lateStartMap: [UUID: Date] = [:]
        var lateFinishMap: [UUID: Date] = [:]

        for taskID in orderedIDs.reversed() {
            guard let task = taskByID[taskID] else { continue }
            let cal = task.calendarID.flatMap { calendarByID[$0] } ?? defaultCalendar

            let succs = successors[taskID] ?? []
            var candidateFinish = projectFinish

            if !succs.isEmpty {
                candidateFinish = .distantFuture
                for (succID, dep) in succs {
                    guard let succLS = lateStartMap[succID],
                          let succLF = lateFinishMap[succID] else { continue }

                    let lagHours = Double(dep.lagHours)
                    let lagSeconds = TimeInterval(lagHours * 3600.0)
                    let allowedFinish: Date

                    switch dep.type {
                    case .finishToStart:
                        allowedFinish = succLS.addingTimeInterval(-lagSeconds)
                    case .startToStart:
                        let allowedStart = succLS.addingTimeInterval(-lagSeconds)
                        allowedFinish = addWorkingHours(
                            from: allowedStart,
                            hours: task.durationHours,
                            projectCalendar: cal,
                            calendar: calendar
                        )
                    case .finishToFinish:
                        allowedFinish = succLF.addingTimeInterval(-lagSeconds)
                    case .startToFinish:
                        let allowedStart = succLF.addingTimeInterval(-lagSeconds)
                        allowedFinish = addWorkingHours(
                            from: allowedStart,
                            hours: task.durationHours,
                            projectCalendar: cal,
                            calendar: calendar
                        )
                    }

                    if allowedFinish < candidateFinish {
                        candidateFinish = allowedFinish
                    }
                }
                if candidateFinish == .distantFuture {
                    candidateFinish = projectFinish
                }
            }

            let lateStart = subtractWorkingHours(
                from: candidateFinish,
                hours: task.durationHours,
                projectCalendar: cal,
                calendar: calendar
            )
            lateFinishMap[taskID] = candidateFinish
            lateStartMap[taskID] = lateStart
        }

        var results: [UUID: ScheduleTaskResult] = [:]
        for task in tasks {
            let es = earlyStartMap[task.id] ?? projectStart
            let ef = earlyFinishMap[task.id] ?? es
            let ls = lateStartMap[task.id] ?? es
            let lf = lateFinishMap[task.id] ?? ef

            let slackHours = max(0, ls.timeIntervalSince(es) / 3600.0)
            let isCritical = !hasCycle && slackHours <= 0.0001

            results[task.id] = ScheduleTaskResult(
                id: task.id,
                earlyStart: es,
                earlyFinish: ef,
                lateStart: ls,
                lateFinish: lf,
                totalSlackHours: slackHours,
                isCritical: isCritical
            )
        }

        return ScheduleResult(
            tasks: results,
            projectStart: projectStart,
            projectFinish: projectFinish,
            hasCycle: hasCycle
        )
    }

    static func workingWindows(
        for date: Date,
        projectCalendar: ProjectCalendar,
        calendar: Calendar = .current
    ) -> [WorkingWindow] {
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart

        let matchingExceptions = projectCalendar.exceptions.filter { ex in
            ex.startDate < dayEnd && ex.endDate >= dayStart
        }
        if let lastException = matchingExceptions.last {
            if !lastException.isWorking { return [] }
            if !lastException.windows.isEmpty { return lastException.windows }
        }

        let weekday = calendar.component(.weekday, from: date)
        return projectCalendar.weeklyWindows[weekday] ?? []
    }

    static func snapToWorkingTime(
        date: Date,
        projectCalendar: ProjectCalendar,
        calendar: Calendar = .current
    ) -> Date {
        var cursor = date
        for _ in 0..<3650 {
            let dayStart = calendar.startOfDay(for: cursor)
            let windows = workingWindows(for: cursor, projectCalendar: projectCalendar, calendar: calendar)
                .sorted { $0.startHour < $1.startHour }

            for window in windows {
                let start = dayStart.addingTimeInterval(TimeInterval(window.startHour * 3600.0))
                let end = dayStart.addingTimeInterval(TimeInterval(window.endHour * 3600.0))
                if cursor < start { return start }
                if cursor >= start && cursor < end { return cursor }
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else { break }
            cursor = nextDay
        }
        return date
    }

    static func addWorkingHours(
        from start: Date,
        hours: Double,
        projectCalendar: ProjectCalendar,
        calendar: Calendar = .current
    ) -> Date {
        var remaining = max(0, hours)
        var cursor = snapToWorkingTime(date: start, projectCalendar: projectCalendar, calendar: calendar)
        if remaining == 0 { return cursor }

        for _ in 0..<3650 {
            let dayStart = calendar.startOfDay(for: cursor)
            let windows = workingWindows(for: cursor, projectCalendar: projectCalendar, calendar: calendar)
                .sorted { $0.startHour < $1.startHour }

            for window in windows {
                let wStart = dayStart.addingTimeInterval(TimeInterval(window.startHour * 3600.0))
                let wEnd = dayStart.addingTimeInterval(TimeInterval(window.endHour * 3600.0))
                guard wEnd > cursor else { continue }
                let effectiveStart = max(cursor, wStart)
                let availableHours = wEnd.timeIntervalSince(effectiveStart) / 3600.0

                if remaining <= availableHours {
                    return effectiveStart.addingTimeInterval(TimeInterval(remaining * 3600.0))
                }
                remaining -= availableHours
                cursor = wEnd
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else { break }
            cursor = nextDay
        }
        return cursor
    }

    static func subtractWorkingHours(
        from finish: Date,
        hours: Double,
        projectCalendar: ProjectCalendar,
        calendar: Calendar = .current
    ) -> Date {
        var remaining = max(0, hours)
        var cursor = finish
        if remaining == 0 { return cursor }

        for _ in 0..<3650 {
            let dayStart = calendar.startOfDay(for: cursor)
            let windows = workingWindows(for: cursor, projectCalendar: projectCalendar, calendar: calendar)
                .sorted { $0.endHour > $1.endHour }

            for window in windows {
                let wStart = dayStart.addingTimeInterval(TimeInterval(window.startHour * 3600.0))
                let wEnd = dayStart.addingTimeInterval(TimeInterval(window.endHour * 3600.0))
                guard wStart < cursor else { continue }
                let effectiveEnd = min(cursor, wEnd)
                let availableHours = effectiveEnd.timeIntervalSince(wStart) / 3600.0

                if remaining <= availableHours {
                    return effectiveEnd.addingTimeInterval(TimeInterval(-remaining * 3600.0))
                }
                remaining -= availableHours
                cursor = wStart
            }
            guard let prevDay = calendar.date(byAdding: .day, value: -1, to: dayStart) else { break }
            cursor = prevDay.addingTimeInterval(24 * 3600)
        }
        return cursor
    }

    private static func topologicalSort(tasks: [ScheduleTaskInput]) -> ([UUID], Bool) {
        let taskIDs = tasks.map(\.id)
        let idSet = Set(taskIDs)
        var inDegree: [UUID: Int] = Dictionary(uniqueKeysWithValues: taskIDs.map { ($0, 0) })
        var adjacency: [UUID: [UUID]] = [:]

        for task in tasks {
            let uniquePreds = Set(task.predecessors.map(\.predecessorId)).intersection(idSet)
            inDegree[task.id] = uniquePreds.count
            for pred in uniquePreds {
                adjacency[pred, default: []].append(task.id)
            }
        }

        var queue = taskIDs.filter { (inDegree[$0] ?? 0) == 0 }
        var order: [UUID] = []

        while !queue.isEmpty {
            let current = queue.removeFirst()
            order.append(current)
            for next in adjacency[current] ?? [] {
                let updated = (inDegree[next] ?? 1) - 1
                inDegree[next] = updated
                if updated == 0 {
                    queue.append(next)
                }
            }
        }

        let hasCycle = order.count < taskIDs.count
        if hasCycle {
            let remaining = taskIDs.filter { !order.contains($0) }
            order.append(contentsOf: remaining)
        }
        return (order, hasCycle)
    }
}
enum ProjectScheduleBridge {
    static func recalculate(_ project: inout ProjectModel) {
        let inputs: [ScheduleTaskInput] = project.tasks.map { task in
            let deps = project.dependencies.filter { $0.successorId == task.id }
            return ScheduleTaskInput(
                id: task.id,
                name: task.name,
                durationHours: Double(task.durationDays) * 8.0,
                calendarID: nil,
                isSummary: false,
                isManual: task.schedulingMode == .manual,
                manualStart: task.startDate,
                manualFinish: task.endDate,
                predecessors: deps
            )
        }

        let result = ScheduleEngine.recalculate(
            projectStart: project.startDate,
            tasks: inputs,
            calendars: [ProjectCalendar()]
        )

        for index in project.tasks.indices {
            let taskID = project.tasks[index].id
            if let res = result.tasks[taskID] {
                project.tasks[index].startDate = res.earlyStart
                project.tasks[index].endDate = res.earlyFinish
            }
        }
    }
}
