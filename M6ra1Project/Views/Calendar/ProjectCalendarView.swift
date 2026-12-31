//
//  ProjectCalendarView.swift
//  M6ra1Project
//

import SwiftUI

struct ProjectCalendarView: View {
    @Binding var project: ProjectModel
    @Binding var selectedTaskID: UUID?

    @Environment(\.colorScheme) private var colorScheme
    @State private var monthAnchor: Date = Date()
    @State private var onlyCritical: Bool = false

    private let calendar = Calendar.current

    private var palette: M6Palette {
        M6Palette.current(scheme: colorScheme)
    }

    private var filteredTasks: [TaskItem] {
        onlyCritical ? project.tasks.filter(\.isCritical) : project.tasks
    }

    private var monthStart: Date {
        let comps = calendar.dateComponents([.year, .month], from: monthAnchor)
        return calendar.date(from: comps) ?? monthAnchor
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: monthStart).capitalized
    }

    private var gridDays: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let leadingBlanks = (firstWeekday - calendar.firstWeekday + 7) % 7

        var days: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                days.append(date)
            }
        }
        while days.count % 7 != 0 {
            days.append(nil)
        }
        return days
    }

    private var weekdaySymbols: [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        let symbols = formatter.shortStandaloneWeekdaySymbols ?? ["Dim", "Lun", "Mar", "Mer", "Jeu", "Ven", "Sam"]
        let startIdx = calendar.firstWeekday - 1
        return Array(symbols[startIdx...]) + Array(symbols[..<startIdx])
    }

    var body: some View {
        let primaryInk = Theme.inkPrimary(for: colorScheme)
        let secondaryInk = Theme.inkSecondary(for: colorScheme)

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Calendrier du projet")
                        .font(.title2.bold())
                        .foregroundStyle(primaryInk)
                    Text("\(monthTitle) · \(filteredTasks.count) tâche(s)")
                        .font(.caption)
                        .foregroundStyle(secondaryInk)
                }

                Spacer()

                Toggle("Critiques uniquement", isOn: $onlyCritical)
                    .toggleStyle(.switch)

                Button("Aujourd'hui") {
                    monthAnchor = Date()
                }
                .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))

                Button("◀") {
                    monthAnchor = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthAnchor
                }
                .buttonStyle(LiquidGlassPillButtonStyle(isActive: false))

                Button("▶") {
                    monthAnchor = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthAnchor
                }
                .buttonStyle(LiquidGlassPillButtonStyle(isActive: true))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption.bold())
                        .foregroundStyle(secondaryInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                }
            }

            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                    ForEach(Array(gridDays.enumerated()), id: \.offset) { _, dateOpt in
                        if let date = dateOpt {
                            dayCell(for: date, primaryInk: primaryInk, secondaryInk: secondaryInk)
                        } else {
                            Color.clear
                                .frame(height: 108)
                        }
                    }
                }
            }
        }
        .padding(20)
        .onAppear {
            if let firstStart = project.tasks.map(\.startDate).min() {
                monthAnchor = firstStart
            }
        }
    }

    private func dayCell(for date: Date, primaryInk: Color, secondaryInk: Color) -> some View {
        let dayTasks = tasksActive(on: date)
        let isToday = calendar.isDateInToday(date)
        let dayNumber = calendar.component(.day, from: date)
        let p = palette

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(dayNumber)")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(isToday ? p.accentBlue : primaryInk)
                Spacer()
                if !dayTasks.isEmpty {
                    Text("\(dayTasks.count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(secondaryInk)
                }
            }

            ForEach(dayTasks.prefix(3)) { task in
                let isSelected = task.id == selectedTaskID
                Text(task.name)
                    .font(.caption2)
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        (task.isCritical ? p.criticalRed : p.accentBlue)
                            .opacity(isSelected ? 0.35 : 0.16),
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                    )
                    .foregroundStyle(task.isCritical ? p.criticalRed : primaryInk)
                    .onTapGesture {
                        selectedTaskID = task.id
                    }
            }

            if dayTasks.count > 3 {
                Text("+\(dayTasks.count - 3) autres")
                    .font(.caption2)
                    .foregroundStyle(secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(height: 108, alignment: .top)
        .background(Theme.innerCardTint(for: colorScheme))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isToday ? p.accentBlue : Color.clear, lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func tasksActive(on date: Date) -> [TaskItem] {
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart

        return filteredTasks.filter { task in
            let taskStart = calendar.startOfDay(for: task.startDate)
            let taskEnd = max(taskStart, calendar.startOfDay(for: task.endDate))
            return taskStart < dayEnd && taskEnd >= dayStart
        }
    }
}
