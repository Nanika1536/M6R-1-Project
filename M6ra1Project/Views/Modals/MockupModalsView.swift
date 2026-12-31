import SwiftUI

struct ProjectInfoModalView: View {
    @Binding var project: ProjectModel
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 16) {
            Text("Informations sur le projet").font(.headline)
            Picker("", selection: $tab) {
                Text("Général").tag(0)
                Text("Champs perso.").tag(1)
                Text("Options").tag(2)
            }
            .pickerStyle(.segmented)

            Form {
                TextField("Titre", text: $project.title)
                DatePicker("Date de début", selection: $project.startDate, displayedComponents: .date)
                Picker("Devise", selection: $project.currencyCode) {
                    ForEach(CurrencyCatalog.all) { c in
                        Text("\(c.code) — \(c.name)").tag(c.code)
                    }
                }
            }

            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                Button("OK") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440, height: 300)
    }
}

struct TaskInfoModalView: View {
    @Binding var task: TaskItem
    @Environment(\.dismiss) private var dismiss

    private var milestoneBinding: Binding<Bool> {
        Binding(
            get: { task.isMilestone },
            set: { isMilestone in
                task.durationDays = isMilestone ? 0 : max(task.durationDays, 1)
            }
        )
    }

    var body: some View {
        TabView {
            Form {
                TextField("Nom", text: $task.name)
                Stepper("Durée : \(task.durationDays) j", value: $task.durationDays, in: 0...365)
                Slider(value: $task.percentComplete, in: 0...100) {
                    Text("% achevé : \(Int(task.percentComplete))%")
                }
                Toggle("Tâche critique", isOn: $task.isCritical)
                Toggle("Jalon", isOn: milestoneBinding)
            }
            .tabItem { Text("Général") }

            Text("Prédécesseurs & contraintes")
                .padding()
                .tabItem { Text("Prédécess.") }

            Text("Ressources affectées")
                .padding()
                .tabItem { Text("Ressources") }

            Text("Avancé")
                .padding()
                .tabItem { Text("Avancé") }

            Text("Notes")
                .padding()
                .tabItem { Text("Notes") }
        }
        .frame(width: 480, height: 310)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                Button("OK") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
    }
}

struct AssignResourcesModalView: View {
    let resources: [ResourceItem]
    @Binding var selectedIDs: Set<UUID>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Affecter des ressources").font(.headline)
            List(resources) { r in
                Toggle(isOn: Binding(
                    get: { selectedIDs.contains(r.id) },
                    set: { checked in
                        if checked {
                            selectedIDs.insert(r.id)
                        } else {
                            selectedIDs.remove(r.id)
                        }
                    }
                )) {
                    HStack {
                        Text(r.name)
                        Spacer()
                        Text("\(Int(r.maxUnits * 100))%")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                Button("OK") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 420, height: 320)
    }
}

struct WorkTimeModalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var calendarName = "Standard"
    @State private var hoursRange = "08:00-12:00, 13:00-17:00"
    @State private var exceptionLabel = "Jour férié 15/08/24"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Modifier le temps de travail").font(.headline)
            Picker("Calendrier", selection: $calendarName) {
                Text("Standard").tag("Standard")
                Text("24h/24").tag("24h/24")
                Text("Équipe chantier").tag("Équipe chantier")
            }
            GroupBox("Horaires (Lundi à vendredi)") {
                TextField("Horaires", text: $hoursRange)
            }
            GroupBox("Exceptions") {
                TextField("Exception", text: $exceptionLabel)
            }
            Spacer()
            HStack {
                Spacer()
                Button("Annuler") { dismiss() }
                Button("OK") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 430, height: 280)
    }
}
