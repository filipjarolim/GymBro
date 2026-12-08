import SwiftUI

struct SupplementEditorView: View {
    @Environment(SupplementStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Supplement
    let isNew: Bool
    @State private var reminderEnabled: Bool
    @State private var morningOn = true
    @State private var eveningOn = false
    @State private var proteinText: String

    init(draft: Supplement, isNew: Bool) {
        _draft = State(initialValue: draft)
        self.isNew = isNew
        _reminderEnabled = State(initialValue: draft.remindersEnabled)
        let times = draft.reminderTimes
        _morningOn = State(initialValue: times.contains { $0.hour < 14 } || times.isEmpty)
        _eveningOn = State(initialValue: times.contains { $0.hour >= 14 })
        _proteinText = State(initialValue: draft.proteinGramsPerDose.map {
            $0.formatted(.number.precision(.fractionLength(0...1)))
        } ?? "")
    }

    var body: some View {
        Form {
            Section("Supplement") {
                Picker("Type", selection: $draft.kind) {
                    ForEach(SupplementKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .onChange(of: draft.kind) { _, kind in
                    if isNew || draft.name == SupplementKind.custom.title || draft.name.isEmpty {
                        draft.name = kind == .custom ? "" : kind.title
                    }
                    draft.doseUnit = kind.defaultUnit
                    if kind == .protein, draft.proteinGramsPerDose == nil {
                        draft.proteinGramsPerDose = 24
                        proteinText = "24"
                    }
                }
                TextField("Name", text: $draft.name)
            }

            Section("Dose") {
                HStack {
                    TextField("Amount", value: $draft.doseValue, format: .number)
                        .keyboardType(.decimalPad)
                    Picker("Unit", selection: $draft.doseUnit) {
                        ForEach(SupplementDoseUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    .labelsHidden()
                }
                if draft.kind == .protein {
                    TextField("Protein grams per dose", text: $proteinText)
                        .keyboardType(.decimalPad)
                }
            }

            Section {
                Toggle("Reminders", isOn: $reminderEnabled)
                if reminderEnabled {
                    Toggle("Morning · 9:00", isOn: $morningOn)
                    Toggle("Evening · 20:00", isOn: $eveningOn)
                }
            } footer: {
                Text("Times are local. You can take a dose early from the checklist.")
            }
        }
        .navigationTitle(isNew ? "New supplement" : "Edit supplement")
        .navigationBarTitleDisplayMode(.inline)
        .gymBroKeyboardDismiss()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && draft.kind == .custom)
            }
        }
    }

    private func save() {
        draft.remindersEnabled = reminderEnabled
        var times: [SupplementReminderTime] = []
        if morningOn { times.append(SupplementReminderTime(hour: 9, minute: 0)) }
        if eveningOn { times.append(SupplementReminderTime(hour: 20, minute: 0)) }
        if times.isEmpty { times = [SupplementReminderTime(hour: 9, minute: 0)] }
        draft.reminderTimes = times
        if draft.kind == .protein {
            draft.proteinGramsPerDose = Double(proteinText.replacingOccurrences(of: ",", with: "."))
        } else {
            draft.proteinGramsPerDose = nil
        }
        store.save(draft)
        dismiss()
    }
}
