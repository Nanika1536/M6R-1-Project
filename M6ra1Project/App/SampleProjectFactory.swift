//
//  SampleProjectFactory.swift
//  M6ra1Project
//
//  Created by M6RA1 on 22/12/2026.
//
import Foundation

enum SampleProjectFactory {
    static func makeProjectAlpha() -> ProjectModel {
        let conception = TaskItem(outlineNumber: "1", level: 0, name: "Conception", durationDays: 10, isSummary: true)
        let cdc = TaskItem(outlineNumber: "1.1", level: 1, name: "Cahier des charges", durationDays: 5, percentComplete: 100)
        let ux = TaskItem(outlineNumber: "1.2", level: 1, name: "Maquettes UX", durationDays: 5, percentComplete: 60)
        let valid = TaskItem(outlineNumber: "1.3", level: 1, name: "Validation", durationDays: 0)

        let dev = TaskItem(outlineNumber: "2", level: 0, name: "Développement", durationDays: 15, isSummary: true)
        let ui = TaskItem(outlineNumber: "2.1", level: 1, name: "Interface macOS", durationDays: 10, percentComplete: 40)
        let engine = TaskItem(outlineNumber: "2.2", level: 1, name: "Moteur de calcul", durationDays: 15, percentComplete: 20)

        let resources = [
            ResourceItem(name: "Cheffe de projet", kind: .work, hourlyRate: 40),
            ResourceItem(name: "Designer UX", kind: .work, hourlyRate: 35),
            ResourceItem(name: "Développeur 1", kind: .work, hourlyRate: 38),
            ResourceItem(name: "Licences", kind: .cost, hourlyRate: 0)
        ]

        var project = ProjectModel(
            title: "Projet Alpha (exemple)",
            startDate: Date(),
            tasks: [conception, cdc, ux, valid, dev, ui, engine],
            dependencies: [
                TaskDependency(predecessorId: cdc.id, successorId: ux.id),
                TaskDependency(predecessorId: ux.id, successorId: valid.id),
                TaskDependency(predecessorId: valid.id, successorId: ui.id),
                TaskDependency(predecessorId: valid.id, successorId: engine.id)
            ],
            resources: resources,
            assignments: [
                ResourceAssignment(taskId: engine.id, resourceId: resources[2].id, units: 1.5)
            ]
        )
        ScheduleEngine.recalculate(project: &project)
        return project
    }
}

