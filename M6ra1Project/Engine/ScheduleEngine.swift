//
//  ScheduleEngine.swift
//  M6ra1Project
//

import Foundation

struct ScheduleTaskInput: Identifiable, Hashable {
    let id: UUID
    var name: String
    var durationHours: Double
    var calendarID: UUID? = nil
    var resourceCalendarIDs: [UUID] = []
    var isSummary: Bool = false
    var isManual: Bool = false
    var manualStart: Date? = nil
    var manualFinish: Date? = nil
    var constraintType: TaskConstraintType = .asSoonAsPossible
    var constraintDate: Date? = nil
    var predecessors: [TaskDependency] = []

    static func == (lhs: ScheduleTaskInput, rhs: ScheduleTaskInput) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.durationHours == rhs.durationHours &&
        lhs.calendarID == rhs.calendarID &&
        lhs.resourceCalendarIDs == rhs.resourceCalendarIDs &&
        lhs.isSummary == rhs.isSummary &&
        lhs.isManual == rhs.isManual &&
        lhs.manualStart == rhs.manualStart &&
        lhs.manualFinish == rhs.manualFinish &&
        lhs.constraintType == rhs.constraintType &&
        lhs.constraintDate == rhs.constraintDate
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(name)
        hasher.combine(durationHours)
        hasher.combine(calendarID)
        hasher.combine(resourceCalendarIDs)
        hasher.combine(isSummary)
        hasher.combine(isManual)
        hasher.combine(manualStart)
        hasher.combine(manualFinish)
        hasher.combine(constraintType)
        hasher.combine(constraintDate)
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

        // Passe avant (Forward pass)
        for taskID in orderedIDs {
            guard let task = taskByID[taskID] else { continue }
            let effectiveCals = effectiveCalendars(
                for: task,
                calendarByID: calendarByID,
                defaultCalendar: defaultCalendar
            )
            let primaryCal = effectiveCals[0]

            if task.isManual, let mStart = task.manualStart {
                let start = snapToAllCalendars(date: mStart, calendars: effectiveCals, calendar: calendar)
                let finish = task.manualFinish ?? addWorkingHours(
                    from: start,
                    hours: task.durationHours,
                    projectCalendar: primaryCal,
                    calendar: calendar
                )
                earlyStartMap[taskID] = start
                earlyFinishMap[taskID] = max(start, finish)
                continue
            }

            var candidateStart = snapToAllCalendars(
                date: projectStart,
                calendars: effectiveCals,
                calendar: calendar
            )

            for dep in task.predecessors {
                let predID = dep.predecessorId
                guard let predStart = earlyStartMap[predID],
                      let predFinish = earlyFinishMap[predID] else { continue }

                let lagSeconds = TimeInterval(dep.effectiveLagHours * 3600.0)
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
                        projectCalendar: primaryCal,
                        calendar: calendar
                    )
                case .startToFinish:
                    let targetFinish = predStart.addingTimeInterval(lagSeconds)
                    requiredDate = subtractWorkingHours(
                        from: targetFinish,
                        hours: task.durationHours,
                        projectCalendar: primaryCal,
                        calendar: calendar
                    )
                }

                let snapped = snapToAllCalendars(
                    date: requiredDate,
                    calendars: effectiveCals,
                    calendar: calendar
                )
                if snapped > candidateStart {
                    candidateStart = snapped
                }
            }

            var finish = addWorkingHours(
                from: candidateStart,
                hours: task.durationHours,
                projectCalendar: primaryCal,
                calendar: calendar
            )

            applyForwardConstraint(
                task: task,
                calendars: effectiveCals,
                calendar: calendar,
                start: &candidateStart,
                finish: &finish
            )

            earlyStartMap[taskID] = candidateStart
            earlyFinishMap[taskID] = max(candidateStart, finish)
        }

        let projectFinish = earlyFinishMap.values.max() ?? projectStart

        // Successeurs
        var successors: [UUID: [(successorID: UUID, dep: TaskDependency)]] = [:]
        for task in tasks {
            for dep in task.predecessors {
                successors[dep.predecessorId, default: []].append((task.id, dep))
            }
        }

        var lateStartMap: [UUID: Date] = [:]
        var lateFinishMap: [UUID: Date] = [:]

        // Passe arrière (Backward pass)
        for taskID in orderedIDs.reversed() {
            guard let task = taskByID[taskID] else { continue }
            let effectiveCals = effectiveCalendars(
                for: task,
                calendarByID: calendarByID,
                defaultCalendar: defaultCalendar
            )
            let primaryCal = effectiveCals[0]

            let succs = successors[taskID] ?? []
            var candidateFinish = projectFinish

            if !succs.isEmpty {
                candidateFinish = .distantFuture
                for (succID, dep) in succs {
                    guard let succLS = lateStartMap[succID],
                          let succLF = lateFinishMap[succID] else { continue }

                    let lagSeconds = TimeInterval(dep.effectiveLagHours * 3600.0)
                    let allowedFinish: Date

                    switch dep.type {
                    case .finishToStart:
                        allowedFinish = succLS.addingTimeInterval(-lagSeconds)
                    case .startToStart:
                        let allowedStart = succLS.addingTimeInterval(-lagSeconds)
                        allowedFinish = addWorkingHours(
                            from: allowedStart,
                            hours: task.durationHours,
                            projectCalendar: primaryCal,
                            calendar: calendar
                        )
                    case .finishToFinish:
                        allowedFinish = succLF.addingTimeInterval(-lagSeconds)
                    case .startToFinish:
                        let allowedStart = succLF.addingTimeInterval(-lagSeconds)
                        allowedFinish = addWorkingHours(
                            from: allowedStart,
                            hours: task.durationHours,
                            projectCalendar: primaryCal,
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

            if task.constraintType == .mustFinishOn, let cDate = task.constraintDate {
                candidateFinish = min(candidateFinish, cDate)
            }

            let lateStart = subtractWorkingHours(
                from: candidateFinish,
                hours: task.durationHours,
                projectCalendar: primaryCal,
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

    private static func effectiveCalendars(
        for task: ScheduleTaskInput,
        calendarByID: [UUID: ProjectCalendar],
        defaultCalendar: ProjectCalendar
    ) -> [ProjectCalendar] {
        var ids: [UUID] = []
        if let taskCalID = task.calendarID { ids.append(taskCalID) }
        ids.append(contentsOf: task.resourceCalendarIDs)

        let resolved = ids.compactMap { calendarByID[$0] }
        return resolved.isEmpty ? [defaultCalendar] : resolved
    }

    private static func isWorkingOnAllCalendars(
        date: Date,
        calendars: [ProjectCalendar],
        calendar: Calendar
    ) -> Bool {
        calendars.allSatisfy { cal in
            !workingWindows(for: date, projectCalendar: cal, calendar: calendar).isEmpty
        }
    }

    private static func snapToAllCalendars(
        date: Date,
        calendars: [ProjectCalendar],
        calendar: Calendar
    ) -> Date {
        var cursor = date
        for _ in 0..<3650 {
            let snappedPerCal = calendars.map {
                snapToWorkingTime(date: cursor, projectCalendar: $0, calendar: calendar)
            }
            let maxSnap = snappedPerCal.max() ?? cursor
            if maxSnap == cursor && isWorkingOnAllCalendars(date: cursor, calendars: calendars, calendar: calendar) {
                return cursor
            }
            cursor = maxSnap
            if isWorkingOnAllCalendars(date: cursor, calendars: calendars, calendar: calendar) {
                return cursor
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: cursor)) else { break }
            cursor = nextDay
        }
        return cursor
    }

    private static func applyForwardConstraint(
        task: ScheduleTaskInput,
        calendars: [ProjectCalendar],
        calendar: Calendar,
        start: inout Date,
        finish: inout Date
    ) {
        guard let cDate = task.constraintDate else { return }
        let snappedDate = snapToAllCalendars(date: cDate, calendars: calendars, calendar: calendar)

        switch task.constraintType {
        case .asSoonAsPossible:
            break
        case .startNoEarlierThan, .mustStartOn:
            if snappedDate > start {
                start = snappedDate
                finish = addWorkingHours(
                    from: start,
                    hours: task.durationHours,
                    projectCalendar: calendars[0],
                    calendar: calendar
                )
            }
        case .mustFinishOn:
            if finish > snappedDate {
                finish = snappedDate
                start = subtractWorkingHours(
                    from: finish,
                    hours: task.durationHours,
                    projectCalendar: calendars[0],
                    calendar: calendar
                )
            }
        }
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

extension ScheduleEngine {
    static func recalculate(project: inout ProjectModel) {
        let hoursPerDay = max(1.0, project.calendar.hoursPerDay)

        let inputs: [ScheduleTaskInput] = project.tasks.map { task in
            let deps = project.dependencies.filter { $0.successorId == task.id }
            return ScheduleTaskInput(
                id: task.id,
                name: task.name,
                durationHours: Double(task.durationDays) * hoursPerDay,
                calendarID: nil,
                resourceCalendarIDs: [],
                isSummary: task.isSummary,
                isManual: task.schedulingMode == .manual,
                manualStart: task.startDate,
                manualFinish: task.endDate,
                constraintType: task.constraintType,
                constraintDate: task.constraintDate,
                predecessors: deps
            )
        }

        let result = recalculate(
            projectStart: project.startDate,
            tasks: inputs,
            calendars: [ProjectCalendar()]
        )

        for index in project.tasks.indices {
            let taskID = project.tasks[index].id
            if let res = result.tasks[taskID] {
                project.tasks[index].startDate = res.earlyStart
                project.tasks[index].endDate = res.earlyFinish
                project.tasks[index].earlyStart = res.earlyStart
                project.tasks[index].earlyFinish = res.earlyFinish
                project.tasks[index].lateStart = res.lateStart
                project.tasks[index].lateFinish = res.lateFinish
                project.tasks[index].totalSlackDays = Int((res.totalSlackHours / hoursPerDay).rounded())
                project.tasks[index].isCritical = res.isCritical
            }
        }
    }
}
