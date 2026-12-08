import SwiftUI

struct SupplementsTodayView: View {
    @Environment(SupplementStore.self) private var store
    @Environment(AthletePulse.self) private var pulse
    @Environment(FoodDiaryStore.self) private var food
    @Environment(WorkoutStore.self) private var workouts
    @Environment(GymBroTheme.self) private var theme
    @State private var draft: Supplement?
    @State private var editingIsNew = true

    private var snapshot: AthletePulseSnapshot {
        pulse.snapshot(food: food, supplements: store, workouts: workouts, sex: theme.sex)
    }

    var body: some View {
        List {
            proteinSection
            adherenceSection
            todaySection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editingIsNew = true
                    draft = Supplement.draft()
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
        }
        .sheet(item: $draft) { item in
            NavigationStack {
                SupplementEditorView(draft: item, isNew: editingIsNew)
            }
        }
        .task {
            await pulse.refreshHealth()
        }
    }

    private var proteinSection: some View {
        Section {
            if let target = snapshot.proteinTarget {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(Int(snapshot.proteinEaten.rounded()))")
                            .font(.system(.largeTitle, design: .rounded).bold())
                            .monospacedDigit()
                        Text("/ \(Int(target.rounded())) g")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Protein")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: min(1, snapshot.proteinEaten / max(target, 1)))
                        .tint(Color.accentColor)
                    Text(proteinCaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } else {
                Text("Connect Apple Health with your weight, or set a protein target, to see a daily goal from your training.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var proteinCaption: String {
        var parts: [String] = []
        if snapshot.foodProtein > 0 {
            parts.append(L10n.text("\(Int(snapshot.foodProtein.rounded())) g from food"))
        }
        if snapshot.supplementProtein > 0 {
            parts.append(L10n.text("\(Int(snapshot.supplementProtein.rounded())) g from powder"))
        }
        if parts.isEmpty {
            return L10n.text("Log meals or protein powder to fill this.")
        }
        return parts.joined(separator: " · ")
    }

    private var adherenceSection: some View {
        Section {
            LabeledContent("Today") {
                Text("\(Int((snapshot.supplementAdherenceToday * 100).rounded()))%")
                    .monospacedDigit()
            }
            LabeledContent("Last 7 days") {
                Text("\(Int((snapshot.supplementAdherenceWeek * 100).rounded()))%")
                    .monospacedDigit()
            }
            if let name = snapshot.nextSupplementName, let time = snapshot.nextSupplementTime {
                LabeledContent("Next") {
                    Text("\(name) · \(time)")
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } header: {
            Text("Stack")
        }
    }

    @ViewBuilder
    private var todaySection: some View {
        if store.active.isEmpty {
            Section {
                Text("Add creatine, vitamins, or protein powder. Reminders use the times you set.")
                    .foregroundStyle(.secondary)
                Button {
                    editingIsNew = true
                    draft = Supplement.draft(kind: .creatine)
                } label: {
                    Label("Add supplement", systemImage: "plus")
                }
            }
        } else {
            Section("Today") {
                ForEach(store.active) { item in
                    SupplementDayRow(supplement: item) {
                        store.logTaken(item)
                    } onEdit: {
                        editingIsNew = false
                        draft = item
                    }
                }
            }
        }
    }
}

private struct SupplementDayRow: View {
    let supplement: Supplement
    var onTake: () -> Void
    var onEdit: () -> Void

    @Environment(SupplementStore.self) private var store

    private var taken: Int {
        store.takenCount(for: supplement)
    }

    private var done: Bool {
        store.isSatisfied(supplement)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: supplement.kind.systemImage)
                .font(.title3)
                .foregroundStyle(.gymBroAccent)
                .frame(width: 36, height: 36)
                .background(
                    .gymBroAccent(opacity: 0.14),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )

            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(supplement.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 8)

            Button(action: onTake) {
                Label(done ? "Done" : "Take", systemImage: done ? "checkmark" : "circle")
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .foregroundStyle(done ? AnyShapeStyle(.gymBroAccent) : AnyShapeStyle(.secondary))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(done ? Text("Taken") : Text("Mark taken"))
        }
        .padding(.vertical, 4)
        .swipeActions {
            Button("Edit") { onEdit() }
            Button(role: .destructive) {
                store.delete(id: supplement.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .gymBroDestructive()
        }
    }

    private var subtitle: String {
        var parts = [supplement.doseLabel]
        if supplement.dailyDoseCount > 1 {
            parts.append(L10n.text("\(taken)/\(supplement.dailyDoseCount)"))
        } else if taken > 0 {
            parts.append(L10n.text("Taken"))
        }
        if let time = supplement.reminderTimes.first, supplement.remindersEnabled {
            parts.append(time.display)
        }
        return parts.joined(separator: " · ")
    }
}
