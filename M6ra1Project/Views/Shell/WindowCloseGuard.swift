//
//  WindowCloseGuard.swift
//  M6ra1Project
//
//  Created by M6RA1 on 01/01/2027.
//
import SwiftUI
import AppKit

/// Intercepte la fermeture de la fenêtre (bouton rouge / Cmd+W) et la fermeture de l'app (Cmd+Q)
/// lorsqu'il reste des modifications non enregistrées.
struct WindowCloseGuard: NSViewRepresentable {
    let hasUnsavedChanges: Bool
    let projectTitle: String
    let onSave: () -> Bool
    let onDiscard: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            context.coordinator.attach(to: window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
        DispatchQueue.main.async {
            guard let window = nsView.window else { return }
            context.coordinator.attach(to: window)
            window.isDocumentEdited = hasUnsavedChanges
        }
    }

    final class Coordinator: NSObject, NSWindowDelegate {
        var parent: WindowCloseGuard
        private weak var attachedWindow: NSWindow?
        private var isHandlingClose = false

        init(parent: WindowCloseGuard) {
            self.parent = parent
        }

        func attach(to window: NSWindow) {
            if attachedWindow === window { return }
            attachedWindow = window
            window.delegate = self

            NotificationCenter.default.removeObserver(self)
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleAppWillTerminate(_:)),
                name: NSApplication.willTerminateNotification,
                object: nil
            )
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            guard parent.hasUnsavedChanges, !isHandlingClose else {
                return true
            }

            isHandlingClose = true
            let choice = promptSaveBeforeLeaving()
            isHandlingClose = false

            switch choice {
            case .save:
                return parent.onSave()
            case .discard:
                parent.onDiscard()
                return true
            case .cancel:
                return false
            }
        }

        @objc private func handleAppWillTerminate(_ notification: Notification) {
            // Garde-fou : la confirmation principale est gérée via applicationShouldTerminate
            // dans AppDelegate ci-dessous.
        }

        private enum Choice {
            case save
            case discard
            case cancel
        }

        private func promptSaveBeforeLeaving() -> Choice {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Modifications non enregistrées"
            alert.informativeText = "Le projet « \(parent.projectTitle) » contient des changements non enregistrés. Veux-tu les enregistrer avant de fermer M6ra1Project ?"
            alert.addButton(withTitle: "Enregistrer")
            alert.addButton(withTitle: "Ignorer")
            alert.addButton(withTitle: "Annuler")

            let response = alert.runModal()
            switch response {
            case .alertFirstButtonReturn:
                return .save
            case .alertSecondButtonReturn:
                return .discard
            default:
                return .cancel
            }
        }
    }
}

/// Délégué applicatif pour intercepter Cmd+Q / Quitter M6ra1Project.
@MainActor
final class AppTerminationDelegate: NSObject, NSApplicationDelegate {
    var hasUnsavedChangesProvider: () -> Bool = { false }
    var projectTitleProvider: () -> String = { "Projet" }
    var saveAction: () -> Bool = { true }
    var discardAction: () -> Void = {}

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard hasUnsavedChangesProvider() else {
            return .terminateNow
        }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Modifications non enregistrées"
        alert.informativeText = "Le projet « \(projectTitleProvider()) » contient des changements non enregistrés. Veux-tu les enregistrer avant de quitter ?"
        alert.addButton(withTitle: "Enregistrer")
        alert.addButton(withTitle: "Ignorer")
        alert.addButton(withTitle: "Annuler")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            return saveAction() ? .terminateNow : .terminateCancel
        case .alertSecondButtonReturn:
            discardAction()
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}
