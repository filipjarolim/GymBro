import SwiftUI
import WidgetKit

struct GymBroEntry: TimelineEntry {
    let date: Date
    let snapshot: WorkoutSnapshot
}

struct GymBroProvider: TimelineProvider {
    func placeholder(in context: Context) -> GymBroEntry {
        GymBroEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (GymBroEntry) -> Void) {
        completion(GymBroEntry(date: .now, snapshot: WorkoutSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GymBroEntry>) -> Void) {
        let entry = GymBroEntry(date: .now, snapshot: WorkoutSnapshot.load())
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct GymBroStreakWidget: Widget {
    let kind = "GymBroStreakWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: GymBroProvider()) { entry in
            GymBroWidgetEntryView(entry: entry)
                .gymBroLocale()
                .gymBroChrome(for: GymBroUserPreferences.athleteSex)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("GymBro Streak")
        .description("Your streak and last workout.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct GymBroLockScreenWidget: Widget {
    let kind = "GymBroLockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: GymBroProvider()) { entry in
            GymBroLockView(entry: entry)
                .gymBroLocale()
                .gymBroChrome(for: GymBroUserPreferences.athleteSex)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("GymBro Lock")
        .description("Streak on Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct GymBroWidgetEntryView: View {
    let entry: GymBroEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("GymBro", systemImage: "figure.strengthtraining.traditional")
                .font(.caption.weight(.semibold))
            Text("\(entry.snapshot.streakDays) day streak")
                .font(.title2.bold())
            Text(entry.snapshot.lastWorkoutTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .preferredColorScheme(GymBroUserPreferences.appearance.colorScheme)
    }
}

struct GymBroLockView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GymBroEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            VStack {
                Text("\(entry.snapshot.streakDays)")
                    .font(.title3.bold())
                Text("days")
                    .font(.caption2)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text("GymBro")
                    .font(.caption.bold())
                Text("\(entry.snapshot.streakDays)d · \(entry.snapshot.lastWorkoutTitle)")
                    .font(.caption2)
                    .lineLimit(2)
            }
        default:
            Text("\(entry.snapshot.streakDays)d streak")
                .font(.caption)
        }
    }
}
