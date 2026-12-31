//
//  DashboardReportView.swift
//  M6ra1Project
//

import SwiftUI

struct DashboardReportView: View {
    let project: ProjectModel

    @Environment(\.colorScheme) private var colorScheme

    private var palette: M6Palette {
        M6Palette.current(scheme: colorScheme)
    }

    private var metrics: EarnedValueMetrics {
        EarnedValueEngine.compute(project: project, asOf: Date())
    }

    private var criticalCount: Int {
        project.tasks.filter(\.isCritical).count
    }

    private var milestoneCount: Int {
        project.tasks.filter(\.isMilestone).count
    }

    private var averageCompletion: Double {
        let leafTasks = project.tasks.filter { !$0.isSummary }
        guard !leafTasks.isEmpty else { return 0 }
        return leafTasks.reduce(0.0) { $0 + $1.percentComplete } / Double(leafTasks.count)
    }

    var body: some View {
        let p = palette

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tableau de bord & valeur acquise")
                            .font(.title2.bold())
                            .foregroundStyle(p.textPrimary)
                        Text("\(project.title) · Devise : \(project.currencyCode)")
                            .font(.subheadline)
                            .foregroundStyle(p.textSecondary)
                    }
                    Spacer()
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 210), spacing: 12)],
                    spacing: 12
                ) {
                    kpiCard(title: "Budget (BAC)", value: formatAmount(metrics.budgetAtCompletion))
                    kpiCard(title: "Valeur planifiée (PV)", value: formatAmount(metrics.plannedValue))
                    kpiCard(title: "Valeur acquise (EV)", value: formatAmount(metrics.earnedValue))
                    kpiCard(title: "Coût réel (AC)", value: formatAmount(metrics.actualCost))
                    kpiCard(
                        title: "CPI (coûts)",
                        value: String(format: "%.2f", metrics.cpi),
                        tint: metrics.cpi >= 1.0 ? p.accentBlue : p.criticalRed
                    )
                    kpiCard(
                        title: "SPI (délais)",
                        value: String(format: "%.2f", metrics.spi),
                        tint: metrics.spi >= 1.0 ? p.accentBlue : p.criticalRed
                    )
                    kpiCard(title: "Estimation finale (EAC)", value: formatAmount(metrics.estimateAtCompletion))
                    kpiCard(
                        title: "Écart final (VAC)",
                        value: formatAmount(metrics.varianceAtCompletion),
                        tint: metrics.varianceAtCompletion >= 0 ? p.textPrimary : p.criticalRed
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Synthèse du planning")
                        .font(.headline)
                        .foregroundStyle(p.textPrimary)

                    HStack(spacing: 20) {
                        statItem(label: "Tâches totales", value: "\(project.tasks.count)")
                        statItem(label: "Tâches critiques", value: "\(criticalCount)")
                        statItem(label: "Jalons", value: "\(milestoneCount)")
                        statItem(label: "Avancement moyen", value: "\(Int(averageCompletion.rounded())) %")
                        statItem(label: "Ressources", value: "\(project.resources.count)")
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(p.elevatedBg)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(20)
        }
    }

    private func formatAmount(_ amount: Double) -> String {
        CurrencyCatalog.format(
            amount: amount,
            currencyCode: project.currencyCode,
            exchangeRate: project.exchangeRateToBase
        )
    }

    private func kpiCard(title: String, value: String, tint: Color? = nil) -> some View {
        let p = palette

        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(p.textSecondary)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(tint ?? p.textPrimary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.elevatedBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func statItem(label: String, value: String) -> some View {
        let p = palette

        return VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(p.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundStyle(p.textSecondary)
        }
    }
}
