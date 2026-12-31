//
//  AllMockupViews.swift
//  M6ra1Project
//
//  Created by M6RA1 on 31/12/2026.
//
import SwiftUI

struct CostSheetMockupView: View {
    let project: ProjectModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let p = M6Palette.current(scheme: colorScheme)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Feuille des coûts")
                    .font(.title3.bold())
                    .foregroundStyle(p.textPrimary)
                Spacer()
                Text(project.currencyCode)
                    .font(.caption.bold())
                    .foregroundStyle(p.textSecondary)
            }
            .padding(14)

            HStack {
                Text("Tâche").frame(maxWidth: .infinity, alignment: .leading)
                Text("Coût fixe").frame(width: 110, alignment: .trailing)
                Text("Coût total").frame(width: 110, alignment: .trailing)
                Text("Référence").frame(width: 110, alignment: .trailing)
                Text("Écart").frame(width: 110, alignment: .trailing)
                Text("Réel").frame(width: 110, alignment: .trailing)
                Text("Restant").frame(width: 110, alignment: .trailing)
            }
            .font(.caption.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(p.accentGreen)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(project.tasks) { task in
                        let budget = task.baseline?.plannedCost ?? Double(max(task.durationDays, 1)) * 100
                        let baseline = task.baseline?.plannedCost ?? budget
                        let variance = budget - baseline
                        let remaining = max(0, budget - task.actualCost)
                        HStack {
                            Text(task.name)
                                .foregroundStyle(p.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(fmt(0))
                                .foregroundStyle(p.textSecondary)
                                .frame(width: 110, alignment: .trailing)
                            Text(fmt(budget))
                                .foregroundStyle(p.textPrimary)
                                .frame(width: 110, alignment: .trailing)
                            Text(fmt(baseline))
                                .foregroundStyle(p.textSecondary)
                                .frame(width: 110, alignment: .trailing)
                            Text(variance > 0 ? "+\(fmt(variance))" : fmt(variance))
                                .foregroundStyle(variance > 0 ? p.criticalRed : p.textPrimary)
                                .frame(width: 110, alignment: .trailing)
                            Text(fmt(task.actualCost))
                                .foregroundStyle(p.textPrimary)
                                .frame(width: 110, alignment: .trailing)
                            Text(fmt(remaining))
                                .foregroundStyle(p.textPrimary)
                                .frame(width: 110, alignment: .trailing)
                        }
                        .font(.callout.monospacedDigit())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        Divider()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .background(p.surfaceBg)
    }

    private func fmt(_ v: Double) -> String {
        CurrencyCatalog.format(amount: v, currencyCode: project.currencyCode, exchangeRate: project.exchangeRateToBase)
    }
}

struct NetworkDiagramMockupView: View {
    let tasks: [TaskItem]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let p = M6Palette.current(scheme: colorScheme)
        ScrollView([.horizontal, .vertical]) {
            HStack(spacing: 24) {
                ForEach(tasks) { t in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(t.name).font(.headline).foregroundStyle(p.textPrimary)
                        Text("Durée : \(t.durationDays) j").font(.caption).foregroundStyle(p.textSecondary)
                        Text("\(Int(t.percentComplete)) %")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(p.textSecondary)
                    }
                    .padding(14)
                    .frame(width: 190, alignment: .leading)
                    .background(p.elevatedBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(t.isCritical ? p.criticalRed : p.border, lineWidth: t.isCritical ? 2 : 1)
                    )
                }
            }
            .padding(24)
        }
    }
}

struct TrackingSheetMockupView: View {
    let tasks: [TaskItem]
    var body: some View {
        Table(tasks) {
            TableColumn("Tâche") { t in Text(t.name) }
            TableColumn("Début réf.") { t in Text(fmt(t.baseline?.startDate ?? t.startDate)) }
            TableColumn("Début réel") { t in Text(fmt(t.startDate)) }
            TableColumn("Fin réf.") { t in Text(fmt(t.baseline?.endDate ?? t.endDate)) }
            TableColumn("% achevé") { t in Text("\(Int(t.percentComplete))%") }
            TableColumn("Durée rest.") { t in
                let rem = max(0, Double(t.durationDays) * (1 - t.percentComplete / 100))
                Text("\(Int(rem.rounded())) j")
            }
        }
    }

    private func fmt(_ d: Date) -> String {
        d.formatted(date: .numeric, time: .omitted)
    }
}

struct TimelineMockupView: View {
    let project: ProjectModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let p = M6Palette.current(scheme: colorScheme)
        VStack(alignment: .leading, spacing: 18) {
            Text("Chronologie").font(.title3.bold()).foregroundStyle(p.textPrimary)
            ForEach(project.tasks.prefix(8)) { t in
                HStack(spacing: 12) {
                    Text(t.name).foregroundStyle(p.textPrimary).frame(width: 180, alignment: .leading)
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 6)
                            .fill(t.isCritical ? p.criticalRed : p.accentBlue)
                            .frame(width: max(40, geo.size.width * CGFloat(max(0.15, t.percentComplete / 100))), height: 14)
                    }
                    .frame(height: 16)
                }
            }
            Spacer()
        }
        .padding(20)
        .background(p.surfaceBg)
    }
}

struct ResourceUsageMockupView: View {
    let resources: [ResourceItem]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let p = M6Palette.current(scheme: colorScheme)
        let weeks = ["S1", "S2", "S3", "S4", "S5"]
        VStack(alignment: .leading, spacing: 0) {
            Text("Utilisation des ressources")
                .font(.title3.bold())
                .foregroundStyle(p.textPrimary)
                .padding(14)
            HStack {
                Text("Ressource / tâche").frame(maxWidth: .infinity, alignment: .leading)
                Text("Travail").frame(width: 80, alignment: .trailing)
                ForEach(weeks, id: \.self) { w in
                    Text(w).frame(width: 70, alignment: .trailing)
                }
            }
            .font(.caption.bold())
            .foregroundStyle(p.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(p.headerBg)

            ForEach(resources) { r in
                HStack {
                    Text(r.name).foregroundStyle(p.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
                    Text("200 h").foregroundStyle(p.textSecondary).frame(width: 80, alignment: .trailing)
                    ForEach(weeks, id: \.self) { _ in
                        Text("40 h").foregroundStyle(p.textPrimary).frame(width: 70, alignment: .trailing)
                    }
                }
                .font(.callout.monospacedDigit())
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                Divider()
            }
            Spacer()
        }
        .background(p.surfaceBg)
    }
}
