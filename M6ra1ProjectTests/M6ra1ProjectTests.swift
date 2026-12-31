//
//  M6ra1ProjectTests.swift
//  M6ra1ProjectTests
//
//  Created by M6RA1 on 22/12/2026.
//
import Testing
@testable import M6ra1Project

struct M6ra1ProjectTests {
    @Test func example() async throws {
        // Test initial conservé
    }

    @Test @MainActor func endToEndSmokeTest() throws {
        var project = SampleProjectFactory.makeProjectAlpha()
        ScheduleEngine.recalculate(project: &project)

        let metrics = EarnedValueEngine.compute(project: project, asOf: project.startDate)
        let xmlData = try MSPDIExporter.exportXMLData(project: project)
        let reimported = try MSPDIImporter.importProject(from: xmlData)

        let csvTasks = try CSVExcelExporter.exportTasksCSVData(project: reimported)
        let csvResources = try CSVExcelExporter.exportResourcesCSVData(project: reimported)
        let pdfData = try PDFReportExporter.exportReportPDFData(project: reimported, metrics: metrics)

        #expect(reimported.tasks.count == project.tasks.count)
        #expect(reimported.dependencies.count == project.dependencies.count)
        #expect(metrics.cpi.isFinite && metrics.spi.isFinite && metrics.estimateAtCompletion.isFinite)
        #expect(!csvTasks.isEmpty && !csvResources.isEmpty && !pdfData.isEmpty)
    }
}
