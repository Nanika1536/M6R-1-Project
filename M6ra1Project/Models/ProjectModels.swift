//
//  ProjectModels.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import Foundation

enum DependencyType: String, Codable, CaseIterable {
    case finishToStart = "FS"
    case startToStart  = "SS"
    case finishToFinish = "FF"
    case startToFinish = "SF"
}

enum TaskSchedulingMode: String, Codable, CaseIterable {
    case automatic = "Planification automatique"
    case manual    = "Planification manuelle"
}

enum TaskConstraintType: String, Codable, CaseIterable {
    case asSoonAsPossible = "Dès que possible"
    case mustStartOn      = "Doit commencer le"
    case mustFinishOn     = "Doit finir le"
    case startNoEarlierThan = "Début au plus tôt"
}

struct TaskDependency: Identifiable, Codable, Equatable {
    var id = UUID()
    var predecessorId: UUID
    var successorId: UUID
    var type: DependencyType = .finishToStart
    var lagDays: Int = 0
    var lagHours: Double = 0
    var effectiveLagHours: Double {
        lagHours != 0 ? lagHours : Double(lagDays) * 8.0
    }
}

struct ResourceItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var kind: ResourceKind
    var hourlyRate: Double // 0 pour ressource de coût pur
    var maxUnits: Double = 1.0 // 1.0 = 100 %
}

struct ResourceAssignment: Identifiable, Codable, Equatable {
    var id = UUID()
    var taskId: UUID
    var resourceId: UUID
    var units: Double // Ex. 1.0 = 100 %, 0.5 = 50 %
    var fixedCost: Double = 0
}

struct TaskBaseline: Codable, Equatable {
    var startDate: Date
    var endDate: Date
    var plannedCost: Double
}

struct TaskItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var outlineNumber: String // Ex. "1", "1.1", "2.1"
    var level: Int = 0 // 0 = phase/résumé, 1 = tâche
    var name: String
    var durationDays: Int // 0 = jalon
    var isSummary: Bool = false
    var isExpanded: Bool = true
    var schedulingMode: TaskSchedulingMode = .automatic
    var constraintType: TaskConstraintType = .asSoonAsPossible
    var constraintDate: Date? = nil
    var deadlineDate: Date? = nil
    var percentComplete: Double = 0 // 0...100
    var actualCost: Double = 0
    var notes: String = ""

    // Champs calculés par ScheduleEngine
    var startDate: Date = Date()
    var endDate: Date = Date()
    var earlyStart: Date = Date()
    var earlyFinish: Date = Date()
    var lateStart: Date = Date()
    var lateFinish: Date = Date()
    var totalSlackDays: Int = 0
    var isCritical: Bool = false
    var baseline: TaskBaseline? = nil

    var isMilestone: Bool { !isSummary && durationDays == 0 }
}

struct WorkCalendar: Codable, Equatable {
    var workDaysOfWeek: Set<Int> = [2, 3, 4, 5, 6] // Lun-Ven (Calendar.weekday)
    var hoursPerDay: Double = 8
    var holidays: Set<Date> = []

    func isWorkingDay(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        if holidays.contains(day) { return false }
        let weekday = calendar.component(.weekday, from: day)
        return workDaysOfWeek.contains(weekday)
    }

    func addWorkingDays(_ days: Int, to date: Date, calendar: Calendar = .current) -> Date {
        guard days != 0 else { return calendar.startOfDay(for: date) }
        let step = days > 0 ? 1 : -1
        var remaining = abs(days)
        var current = calendar.startOfDay(for: date)
        while remaining > 0 {
            current = calendar.date(byAdding: .day, value: step, to: current) ?? current
            if isWorkingDay(current, calendar: calendar) {
                remaining -= 1
            }
        }
        return current
    }

    func workingDaysBetween(start: Date, end: Date, calendar: Calendar = .current) -> Int {
        let s = calendar.startOfDay(for: start)
        let e = calendar.startOfDay(for: end)
        guard e > s else { return 0 }
        var count = 0
        var cur = s
        while cur < e {
            if isWorkingDay(cur, calendar: calendar) { count += 1 }
            cur = calendar.date(byAdding: .day, value: 1, to: cur) ?? cur
        }
        return count
    }
}

struct EarnedValueMetrics: Equatable {
    var plannedValue: Double // CBTP / PV
    var earnedValue: Double  // CBTE / EV
    var actualCost: Double   // CPTE / AC
    var cpi: Double          // EV / AC (IPC)
    var spi: Double          // EV / PV (SPI)
    var budgetAtCompletion: Double
    var estimateAtCompletion: Double
    var varianceAtCompletion: Double
}

struct ProjectModel: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var startDate: Date
    var calendar: WorkCalendar = WorkCalendar()
    var tasks: [TaskItem]
    var dependencies: [TaskDependency]
    var resources: [ResourceItem]
    var assignments: [ResourceAssignment]
    var currencyCode: String = "EUR"
    var exchangeRateToBase: Double = 1.0
}

struct CurrencyInfo: Identifiable, Hashable, Codable {
    var id: String { code }
    let code: String      // ISO 4217 (ex. "EUR", "MGA", "USD")
    let name: String      // Libellé affiché
    let symbol: String    // Symbole ou code court
}

enum CurrencyCatalog {
    private static let priorityCodes: [String] = ["MGA", "EUR", "USD", "GBP", "CHF", "CAD", "ZAR", "MUR"]

    /// Toutes les devises ISO 4217 reconnues par macOS, avec MGA et les devises clés en tête
    static let all: [CurrencyInfo] = {
        let locale = Locale(identifier: "fr_FR")
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency

        let items: [CurrencyInfo] = Locale.Currency.isoCurrencies.map { currency in
            let code = currency.identifier
            let name = locale.localizedString(forCurrencyCode: code)?.capitalized ?? code
            formatter.currencyCode = code
            let symbol = formatter.currencySymbol ?? code
            return CurrencyInfo(code: code, name: name, symbol: symbol)
        }

        let byCode = Dictionary(uniqueKeysWithValues: items.map { ($0.code, $0) })
        let prioritySet = Set(priorityCodes)

        let pinned = priorityCodes.compactMap { byCode[$0] }
        let rest = items
            .filter { !prioritySet.contains($0.code) }
            .sorted { $0.code < $1.code }

        return pinned + rest
    }()

    static func format(
        amount: Double,
        currencyCode: String,
        exchangeRate: Double = 1.0
    ) -> String {
        let converted = amount * exchangeRate
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.maximumFractionDigits = (currencyCode == "JPY" || currencyCode == "MGA") ? 0 : 2
        return formatter.string(from: NSNumber(value: converted))
            ?? "\(String(format: "%.2f", converted)) \(currencyCode)"
    }
}
