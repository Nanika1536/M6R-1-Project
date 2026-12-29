//
//  CalendarModels.swift
//  M6ra1Project
//

import Foundation

struct WorkingWindow: Codable, Hashable {
    var startHour: Double // ex. 9.0
    var endHour: Double   // ex. 17.0

    var durationHours: Double {
        max(0, endHour - startHour)
    }
}

struct CalendarException: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var startDate: Date
    var endDate: Date
    var isWorking: Bool
    var windows: [WorkingWindow]

    init(
        id: UUID = UUID(),
        name: String = "",
        startDate: Date,
        endDate: Date,
        isWorking: Bool = false,
        windows: [WorkingWindow] = []
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.isWorking = isWorking
        self.windows = windows
    }
}

struct ProjectCalendar: Identifiable, Codable, Hashable {
    let id: UUID
    var mspdiUID: Int
    var name: String
    /// Clé : weekday (1 = dimanche ... 7 = samedi selon Calendar)
    var weeklyWindows: [Int: [WorkingWindow]]
    var exceptions: [CalendarException]

    init(
        id: UUID = UUID(),
        mspdiUID: Int = 1,
        name: String = "Standard",
        weeklyWindows: [Int: [WorkingWindow]] = ProjectCalendar.defaultWeeklyWindows(),
        exceptions: [CalendarException] = []
    ) {
        self.id = id
        self.mspdiUID = mspdiUID
        self.name = name
        self.weeklyWindows = weeklyWindows
        self.exceptions = exceptions
    }

    static func defaultWeeklyWindows() -> [Int: [WorkingWindow]] {
        let standardDay = [WorkingWindow(startHour: 9, endHour: 12), WorkingWindow(startHour: 13, endHour: 17)]
        return [
            1: [],
            2: standardDay,
            3: standardDay,
            4: standardDay,
            5: standardDay,
            6: standardDay,
            7: []
        ]
    }
}
