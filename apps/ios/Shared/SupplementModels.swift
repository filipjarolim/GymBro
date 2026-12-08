import Foundation

enum SupplementKind: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case creatine
    case protein
    case vitaminD
    case vitaminC
    case omega3
    case multivitamin
    case magnesium
    case zinc
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .creatine: L10n.text("Creatine")
        case .protein: L10n.text("Protein powder")
        case .vitaminD: L10n.text("Vitamin D")
        case .vitaminC: L10n.text("Vitamin C")
        case .omega3: L10n.text("Omega-3")
        case .multivitamin: L10n.text("Multivitamin")
        case .magnesium: L10n.text("Magnesium")
        case .zinc: L10n.text("Zinc")
        case .custom: L10n.text("Custom")
        }
    }

    var systemImage: String {
        switch self {
        case .creatine: "bolt.fill"
        case .protein: "takeoutbag.and.cup.and.straw.fill"
        case .vitaminD, .vitaminC: "sun.max.fill"
        case .omega3: "drop.fill"
        case .multivitamin: "pills.fill"
        case .magnesium, .zinc: "leaf.fill"
        case .custom: "plus"
        }
    }

    var defaultUnit: SupplementDoseUnit {
        switch self {
        case .creatine, .protein, .magnesium, .zinc: .grams
        case .vitaminD: .iu
        case .vitaminC, .omega3: .milligrams
        case .multivitamin, .custom: .servings
        }
    }
}

enum SupplementDoseUnit: String, Codable, CaseIterable, Identifiable, Sendable, Hashable {
    case grams
    case milligrams
    case iu
    case servings
    case capsules

    var id: String { rawValue }

    var title: String {
        switch self {
        case .grams: "g"
        case .milligrams: "mg"
        case .iu: "IU"
        case .servings: L10n.text("serving")
        case .capsules: L10n.text("capsule")
        }
    }
}

struct SupplementReminderTime: Codable, Hashable, Identifiable, Sendable {
    var hour: Int
    var minute: Int

    var id: String { "\(hour):\(minute)" }

    var dateComponents: DateComponents {
        DateComponents(hour: hour, minute: minute)
    }

    var display: String {
        let comps = DateComponents(hour: hour, minute: minute)
        let date = Calendar.current.date(from: comps) ?? .now
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(AppLanguageController.resolvedLocale))
    }
}

struct Supplement: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var name: String
    var kind: SupplementKind
    var doseValue: Double
    var doseUnit: SupplementDoseUnit
    var reminderTimes: [SupplementReminderTime]
    var remindersEnabled: Bool
    var isActive: Bool
    /// Grams of protein contributed when this dose is logged (protein powder).
    var proteinGramsPerDose: Double?
    var createdAt: Date

    static func draft(kind: SupplementKind = .custom) -> Supplement {
        Supplement(
            id: UUID(),
            name: kind == .custom ? "" : kind.title,
            kind: kind,
            doseValue: kind == .creatine ? 5 : (kind == .protein ? 30 : 1),
            doseUnit: kind.defaultUnit,
            reminderTimes: [SupplementReminderTime(hour: 9, minute: 0)],
            remindersEnabled: true,
            isActive: true,
            proteinGramsPerDose: kind == .protein ? 24 : nil,
            createdAt: .now
        )
    }

    var doseLabel: String {
        let value = doseValue.formatted(.number.precision(.fractionLength(0...1)).locale(AppLanguageController.resolvedLocale))
        return "\(value) \(doseUnit.title)"
    }

    /// How many doses are expected on a calendar day.
    var dailyDoseCount: Int {
        max(1, reminderTimes.count)
    }
}

struct SupplementLog: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var supplementID: UUID
    var takenAt: Date
    var doseValue: Double
    var proteinGrams: Double?
}

enum SupplementCatalog {
    /// Small starter stack — not a pharmacy database.
    static let starters: [Supplement] = [
        make(.creatine, dose: 5, unit: .grams, hour: 9),
        make(.protein, dose: 1, unit: .servings, hour: 10, protein: 24),
        make(.multivitamin, dose: 1, unit: .capsules, hour: 9),
        make(.vitaminD, dose: 2000, unit: .iu, hour: 9),
        make(.omega3, dose: 1000, unit: .milligrams, hour: 20),
    ]

    private static func make(
        _ kind: SupplementKind,
        dose: Double,
        unit: SupplementDoseUnit,
        hour: Int,
        protein: Double? = nil
    ) -> Supplement {
        var item = Supplement.draft(kind: kind)
        item.doseValue = dose
        item.doseUnit = unit
        item.reminderTimes = [SupplementReminderTime(hour: hour, minute: 0)]
        item.proteinGramsPerDose = protein
        return item
    }
}

enum SupplementPersistence {
    private static let fileName = "supplements.json"
    private static let logFileName = "supplement-log.json"

    struct Payload: Codable {
        var supplements: [Supplement]
        var logs: [SupplementLog]
    }

    static func load() -> Payload {
        let supplements = load([Supplement].self, fileName: fileName) ?? []
        let logs = load([SupplementLog].self, fileName: logFileName) ?? []
        return Payload(supplements: supplements, logs: logs)
    }

    static func save(supplements: [Supplement], logs: [SupplementLog]) {
        save(supplements, fileName: fileName)
        save(Array(logs.prefix(2_000)), fileName: logFileName)
    }

    private static func containerURL() -> URL {
        if let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: GymBroSharedConstants.appGroupID
        ) {
            return group
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func fileURL(fileName: String) -> URL {
        containerURL().appending(path: fileName)
    }

    private static func load<T: Decodable>(_ type: T.Type, fileName: String) -> T? {
        guard let data = try? Data(contentsOf: fileURL(fileName: fileName)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func save<T: Encodable>(_ value: T, fileName: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: fileURL(fileName: fileName), options: [.atomic])
    }
}

enum SupplementAdherence {
    /// Scheduled doses for `day` across active supplements with reminders.
    static func scheduledDoseCount(supplements: [Supplement], on day: Date = .now) -> Int {
        _ = day
        return supplements
            .filter(\.isActive)
            .reduce(0) { $0 + ($1.remindersEnabled ? $1.dailyDoseCount : max(1, $1.reminderTimes.isEmpty ? 1 : $1.reminderTimes.count)) }
    }

    static func takenDoseCount(logs: [SupplementLog], supplements: [Supplement], on day: Date = .now) -> Int {
        let calendar = Calendar.current
        let activeIDs = Set(supplements.filter(\.isActive).map(\.id))
        return logs.filter { activeIDs.contains($0.supplementID) && calendar.isDate($0.takenAt, inSameDayAs: day) }.count
    }

    /// 0…1 for a single day.
    static func dayRatio(supplements: [Supplement], logs: [SupplementLog], on day: Date = .now) -> Double {
        let scheduled = scheduledDoseCount(supplements: supplements, on: day)
        guard scheduled > 0 else { return 1 }
        let taken = min(scheduled, takenDoseCount(logs: logs, supplements: supplements, on: day))
        return Double(taken) / Double(scheduled)
    }

    /// Average daily ratio over the last `days` days (including today).
    static func averageRatio(supplements: [Supplement], logs: [SupplementLog], days: Int = 7, now: Date = .now) -> Double {
        let calendar = Calendar.current
        guard days > 0 else { return 0 }
        var total = 0.0
        for offset in 0 ..< days {
            let day = calendar.date(byAdding: .day, value: -offset, to: now) ?? now
            total += dayRatio(supplements: supplements, logs: logs, on: day)
        }
        return total / Double(days)
    }

    static func reminderIdentifier(supplementID: UUID, time: SupplementReminderTime) -> String {
        "com.gymbro.supplement.\(supplementID.uuidString).\(time.hour).\(time.minute)"
    }
}
