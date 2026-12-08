import Foundation

enum SetEffort: String, Codable, Sendable, Hashable, CaseIterable, Identifiable {
    case warmup
    case mid
    case failure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .warmup: "Warm-up"
        case .mid: "Working"
        case .failure: "Failure"
        }
    }

    var systemImage: String {
        switch self {
        case .warmup: "flame.fill"
        case .mid: "bolt.fill"
        case .failure: "xmark"
        }
    }

    var shortTitle: String {
        switch self {
        case .warmup: "W"
        case .mid: "•"
        case .failure: "F"
        }
    }
}

enum LimbLoad: String, Codable, Sendable, Hashable, CaseIterable {
    case bilateral
    case left
    case right

    var displayName: String {
        switch self {
        case .bilateral: L10n.text("Bilateral")
        case .left: L10n.text("Left")
        case .right: L10n.text("Right")
        }
    }

    var shortSymbol: String {
        switch self {
        case .bilateral: L10n.text("B")
        case .left: L10n.text("L")
        case .right: L10n.text("R")
        }
    }
}

struct WorkoutSet: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var weightKg: Double?
    var reps: Int
    var limbLoad: LimbLoad
    var effort: SetEffort
    var completedAt: Date

    init(
        id: UUID = UUID(),
        weightKg: Double? = nil,
        reps: Int,
        limbLoad: LimbLoad = .bilateral,
        effort: SetEffort = .mid,
        completedAt: Date = .now
    ) {
        self.id = id
        self.weightKg = weightKg
        self.reps = reps
        self.limbLoad = limbLoad
        self.effort = effort
        self.completedAt = completedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, weightKg, reps, limbLoad, effort, completedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        weightKg = try container.decodeIfPresent(Double.self, forKey: .weightKg)
        reps = try container.decode(Int.self, forKey: .reps)
        limbLoad = try container.decodeIfPresent(LimbLoad.self, forKey: .limbLoad) ?? .bilateral
        effort = try container.decodeIfPresent(SetEffort.self, forKey: .effort) ?? .mid
        completedAt = try container.decode(Date.self, forKey: .completedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(weightKg, forKey: .weightKg)
        try container.encode(reps, forKey: .reps)
        try container.encode(limbLoad, forKey: .limbLoad)
        try container.encode(effort, forKey: .effort)
        try container.encode(completedAt, forKey: .completedAt)
    }
}

struct WorkoutExerciseEntry: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var wgerExerciseID: Int?
    var name: String
    /// Muscle tags from wger (`MuscleGroup.rawValue`), persisted with the workout.
    var muscleGroupRawValues: [String]
    var sets: [WorkoutSet]
    var note: String?
    var plannedReps: Int?
    var plannedWeightKg: Double?
    var plannedLimb: LimbLoad?

    init(
        id: UUID = UUID(),
        wgerExerciseID: Int? = nil,
        name: String,
        muscleGroupRawValues: [String] = [],
        sets: [WorkoutSet] = [],
        note: String? = nil,
        plannedReps: Int? = nil,
        plannedWeightKg: Double? = nil,
        plannedLimb: LimbLoad? = nil
    ) {
        self.id = id
        self.wgerExerciseID = wgerExerciseID
        self.name = name
        self.muscleGroupRawValues = muscleGroupRawValues
        self.sets = sets
        self.note = note
        self.plannedReps = plannedReps
        self.plannedWeightKg = plannedWeightKg
        self.plannedLimb = plannedLimb
    }

    var lastSet: WorkoutSet? { sets.last }

    enum CodingKeys: String, CodingKey {
        case id, wgerExerciseID, name, muscleGroupRawValues, sets
        case note, plannedReps, plannedWeightKg, plannedLimb
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        wgerExerciseID = try container.decodeIfPresent(Int.self, forKey: .wgerExerciseID)
        name = try container.decode(String.self, forKey: .name)
        muscleGroupRawValues = try container.decodeIfPresent([String].self, forKey: .muscleGroupRawValues) ?? []
        sets = try container.decodeIfPresent([WorkoutSet].self, forKey: .sets) ?? []
        note = try container.decodeIfPresent(String.self, forKey: .note)
        plannedReps = try container.decodeIfPresent(Int.self, forKey: .plannedReps)
        plannedWeightKg = try container.decodeIfPresent(Double.self, forKey: .plannedWeightKg)
        plannedLimb = try container.decodeIfPresent(LimbLoad.self, forKey: .plannedLimb)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(wgerExerciseID, forKey: .wgerExerciseID)
        try container.encode(name, forKey: .name)
        try container.encode(muscleGroupRawValues, forKey: .muscleGroupRawValues)
        try container.encode(sets, forKey: .sets)
        try container.encodeIfPresent(note, forKey: .note)
        try container.encodeIfPresent(plannedReps, forKey: .plannedReps)
        try container.encodeIfPresent(plannedWeightKg, forKey: .plannedWeightKg)
        try container.encodeIfPresent(plannedLimb, forKey: .plannedLimb)
    }
}

struct WorkoutSession: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var name: String
    var startedAt: Date
    var endedAt: Date?
    var exercises: [WorkoutExerciseEntry]
    var activityKind: ActivityKind
    var distanceMeters: Double?
    var route: [RouteCoordinate]?

    init(
        id: UUID = UUID(),
        name: String,
        startedAt: Date = .now,
        endedAt: Date? = nil,
        exercises: [WorkoutExerciseEntry] = [],
        activityKind: ActivityKind = .strength,
        distanceMeters: Double? = nil,
        route: [RouteCoordinate]? = nil
    ) {
        self.id = id
        self.name = name
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.exercises = exercises
        self.activityKind = activityKind
        self.distanceMeters = distanceMeters
        self.route = route
    }

    enum CodingKeys: String, CodingKey {
        case id, name, startedAt, endedAt, exercises, activityKind, distanceMeters, route
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        endedAt = try container.decodeIfPresent(Date.self, forKey: .endedAt)
        exercises = try container.decodeIfPresent([WorkoutExerciseEntry].self, forKey: .exercises) ?? []
        activityKind = try container.decodeIfPresent(ActivityKind.self, forKey: .activityKind) ?? .strength
        distanceMeters = try container.decodeIfPresent(Double.self, forKey: .distanceMeters)
        route = try container.decodeIfPresent([RouteCoordinate].self, forKey: .route)
    }

    var isActive: Bool { endedAt == nil }

    var isStrengthWorkout: Bool { activityKind == .strength }

    var totalSets: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    var duration: TimeInterval {
        let end = endedAt ?? .now
        return max(0, end.timeIntervalSince(startedAt))
    }

    var currentExerciseName: String {
        exercises.last?.name ?? L10n.text("Add exercise")
    }
}

struct ExerciseDraftSnapshot: Codable, Sendable, Equatable {
    var reps: Int
    var weightKg: Double?
    var limb: LimbLoad
}

struct ActiveWorkoutMeta: Codable, Sendable, Equatable {
    var currentExerciseID: UUID?
    var draftReps: Int = 10
    var draftWeightKg: Double?
    var draftLimb: LimbLoad = .bilateral
    var defaultRestSeconds: Int = 90
    var restEndsAt: Date?
    var cardioPaused: Bool = false
    var lastSpeedMps: Double?
    /// Per-exercise draft cache so switching lifts does not clobber inputs.
    var draftsByExercise: [String: ExerciseDraftSnapshot] = [:]

    static let `default` = ActiveWorkoutMeta()

    enum CodingKeys: String, CodingKey {
        case currentExerciseID
        case draftReps
        case draftWeightKg
        case draftLimb
        case defaultRestSeconds
        case restEndsAt
        case cardioPaused
        case lastSpeedMps
        case draftsByExercise
    }

    init(
        currentExerciseID: UUID? = nil,
        draftReps: Int = 10,
        draftWeightKg: Double? = nil,
        draftLimb: LimbLoad = .bilateral,
        defaultRestSeconds: Int = 90,
        restEndsAt: Date? = nil,
        cardioPaused: Bool = false,
        lastSpeedMps: Double? = nil,
        draftsByExercise: [String: ExerciseDraftSnapshot] = [:]
    ) {
        self.currentExerciseID = currentExerciseID
        self.draftReps = draftReps
        self.draftWeightKg = draftWeightKg
        self.draftLimb = draftLimb
        self.defaultRestSeconds = defaultRestSeconds
        self.restEndsAt = restEndsAt
        self.cardioPaused = cardioPaused
        self.lastSpeedMps = lastSpeedMps
        self.draftsByExercise = draftsByExercise
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        currentExerciseID = try container.decodeIfPresent(UUID.self, forKey: .currentExerciseID)
        draftReps = try container.decodeIfPresent(Int.self, forKey: .draftReps) ?? 10
        draftWeightKg = try container.decodeIfPresent(Double.self, forKey: .draftWeightKg)
        draftLimb = try container.decodeIfPresent(LimbLoad.self, forKey: .draftLimb) ?? .bilateral
        defaultRestSeconds = try container.decodeIfPresent(Int.self, forKey: .defaultRestSeconds) ?? 90
        restEndsAt = try container.decodeIfPresent(Date.self, forKey: .restEndsAt)
        cardioPaused = try container.decodeIfPresent(Bool.self, forKey: .cardioPaused) ?? false
        lastSpeedMps = try container.decodeIfPresent(Double.self, forKey: .lastSpeedMps)
        draftsByExercise = try container.decodeIfPresent([String: ExerciseDraftSnapshot].self, forKey: .draftsByExercise) ?? [:]
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(currentExerciseID, forKey: .currentExerciseID)
        try container.encode(draftReps, forKey: .draftReps)
        try container.encodeIfPresent(draftWeightKg, forKey: .draftWeightKg)
        try container.encode(draftLimb, forKey: .draftLimb)
        try container.encode(defaultRestSeconds, forKey: .defaultRestSeconds)
        try container.encodeIfPresent(restEndsAt, forKey: .restEndsAt)
        try container.encode(cardioPaused, forKey: .cardioPaused)
        try container.encodeIfPresent(lastSpeedMps, forKey: .lastSpeedMps)
        if !draftsByExercise.isEmpty {
            try container.encode(draftsByExercise, forKey: .draftsByExercise)
        }
    }

    mutating func rememberDraft(for exerciseID: UUID) {
        draftsByExercise[exerciseID.uuidString] = ExerciseDraftSnapshot(
            reps: draftReps,
            weightKg: draftWeightKg,
            limb: draftLimb
        )
    }

    mutating func restoreDraft(for exerciseID: UUID) -> Bool {
        guard let saved = draftsByExercise[exerciseID.uuidString] else { return false }
        draftReps = saved.reps
        draftWeightKg = saved.weightKg
        draftLimb = saved.limb
        return true
    }
}

struct WorkoutPresetExercise: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var name: String
    var wgerExerciseID: Int?
    var muscleGroupRawValues: [String]
    var targetReps: Int?
    var targetWeightKg: Double?
    var limb: LimbLoad
    var note: String?

    init(
        id: UUID = UUID(),
        name: String,
        wgerExerciseID: Int? = nil,
        muscleGroupRawValues: [String] = [],
        targetReps: Int? = nil,
        targetWeightKg: Double? = nil,
        limb: LimbLoad = .bilateral,
        note: String? = nil
    ) {
        self.id = id
        self.name = name
        self.wgerExerciseID = wgerExerciseID
        self.muscleGroupRawValues = muscleGroupRawValues
        self.targetReps = targetReps
        self.targetWeightKg = targetWeightKg
        self.limb = limb
        self.note = note
    }
}

struct WorkoutPreset: Codable, Identifiable, Sendable, Hashable {
    var id: UUID
    var name: String
    var exercises: [WorkoutPresetExercise]

    init(id: UUID = UUID(), name: String, exercises: [WorkoutPresetExercise]) {
        self.id = id
        self.name = name
        self.exercises = exercises
    }

    init(from session: WorkoutSession) {
        let targets = session.exercises.map { entry in
            let working = entry.sets.last { $0.effort != .warmup } ?? entry.sets.last
            return WorkoutPresetExercise(
                name: entry.name,
                wgerExerciseID: entry.wgerExerciseID,
                muscleGroupRawValues: entry.muscleGroupRawValues,
                targetReps: working?.reps ?? entry.plannedReps,
                targetWeightKg: working?.weightKg ?? entry.plannedWeightKg,
                limb: working?.limbLoad ?? entry.plannedLimb ?? .bilateral,
                note: entry.note
            )
        }
        self.init(name: session.name, exercises: targets)
    }

    /// Built from Filip's Upper B notes. `#` splits past sessions, so the preset
    /// keeps the exercise order and the latest clear working target, not every old set.
    static let upperB = WorkoutPreset(
        id: UUID(uuidString: "B2A1C3D4-E5F6-4789-A012-3456789ABCDE")!,
        name: "Upper B",
        exercises: [
            WorkoutPresetExercise(
                name: "Incline dumbbell press",
                muscleGroupRawValues: [MuscleGroup.chest.rawValue, MuscleGroup.shoulders.rawValue, MuscleGroup.triceps.rawValue],
                targetReps: 5,
                targetWeightKg: 35
            ),
            WorkoutPresetExercise(
                name: "Machine unilateral lat pulldown",
                muscleGroupRawValues: [MuscleGroup.lats.rawValue],
                targetReps: 7,
                targetWeightKg: 65,
                note: "Per side"
            ),
            WorkoutPresetExercise(
                name: "Pec fly",
                muscleGroupRawValues: [MuscleGroup.chest.rawValue],
                targetReps: 9,
                targetWeightKg: 80
            ),
            WorkoutPresetExercise(
                name: "Lateral raise",
                muscleGroupRawValues: [MuscleGroup.shoulders.rawValue],
                targetReps: 10,
                targetWeightKg: 15,
                note: "Lean forward and keep the shoulder fixed"
            ),
            WorkoutPresetExercise(
                name: "Rear delt single-arm machine",
                muscleGroupRawValues: [MuscleGroup.shoulders.rawValue],
                targetReps: 9,
                targetWeightKg: 50,
                note: "Per side"
            ),
            WorkoutPresetExercise(
                name: "Tricep pushdown",
                muscleGroupRawValues: [MuscleGroup.triceps.rawValue],
                targetReps: 8,
                targetWeightKg: 32.5,
                note: "Unilateral option at 25 kg"
            ),
            WorkoutPresetExercise(
                name: "Preacher curl",
                muscleGroupRawValues: [MuscleGroup.biceps.rawValue],
                targetReps: 7,
                targetWeightKg: 20
            ),
            WorkoutPresetExercise(
                name: "Push-up",
                muscleGroupRawValues: [MuscleGroup.chest.rawValue, MuscleGroup.triceps.rawValue],
                note: "Last note was 67"
            ),
            WorkoutPresetExercise(
                name: "Weighted dip",
                muscleGroupRawValues: [MuscleGroup.chest.rawValue, MuscleGroup.triceps.rawValue],
                targetReps: 8,
                targetWeightKg: 22.5
            ),
        ]
    )
}

struct RecentExercisePick: Codable, Sendable, Identifiable, Hashable {
    var name: String
    var wgerExerciseID: Int?

    var id: String {
        if let wgerExerciseID {
            return "w:\(wgerExerciseID)"
        }
        return "n:\(name.lowercased())"
    }

    init(wgerExerciseID: Int?, name: String) {
        self.wgerExerciseID = wgerExerciseID
        self.name = name
    }
}

/// User-created exercise that stays in the picker forever.
struct CustomExercise: Codable, Sendable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var muscleGroupRawValues: [String]
    var createdAt: Date

    var muscleGroups: [MuscleGroup] {
        MuscleGroup.fromStored(rawValues: muscleGroupRawValues)
    }

    init(
        id: UUID = UUID(),
        name: String,
        muscleGroups: [MuscleGroup],
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.muscleGroupRawValues = muscleGroups.map(\.rawValue)
        self.createdAt = createdAt
    }
}

enum WorkoutPersistence {
    private static let historyFileName = "workout-history.json"
    private static let activeFileName = "active-workout.json"
    private static let metaFileName = "active-workout-meta.json"
    private static let recentFileName = "recent-exercises.json"
    private static let customExercisesFileName = "custom-exercises.json"
    private static let presetsFileName = "workout-presets.json"

    static func loadHistory() -> [WorkoutSession] {
        load([WorkoutSession].self, fileName: historyFileName) ?? []
    }

    static let maxHistorySessions = 500

    static func saveHistory(_ sessions: [WorkoutSession]) {
        let capped = Array(sessions.prefix(maxHistorySessions))
        save(capped, fileName: historyFileName)
    }

    static func loadActive() -> WorkoutSession? {
        load(WorkoutSession.self, fileName: activeFileName)
    }

    static func saveActive(_ session: WorkoutSession?) {
        if let session {
            save(session, fileName: activeFileName)
        } else {
            delete(fileName: activeFileName)
        }
    }

    static func loadMeta() -> ActiveWorkoutMeta {
        load(ActiveWorkoutMeta.self, fileName: metaFileName) ?? .default
    }

    static func saveMeta(_ meta: ActiveWorkoutMeta) {
        save(meta, fileName: metaFileName)
    }

    static func clearMeta() {
        delete(fileName: metaFileName)
    }

    static func loadRecentExercises() -> [RecentExercisePick] {
        load([RecentExercisePick].self, fileName: recentFileName) ?? []
    }

    static func saveRecentExercises(_ items: [RecentExercisePick]) {
        save(items, fileName: recentFileName)
    }

    static func loadCustomExercises() -> [CustomExercise] {
        load([CustomExercise].self, fileName: customExercisesFileName) ?? []
    }

    static func saveCustomExercises(_ items: [CustomExercise]) {
        save(items, fileName: customExercisesFileName)
    }

    static func upsertCustomExercise(_ exercise: CustomExercise) {
        var items = loadCustomExercises()
        let key = exercise.name.lowercased()
        items.removeAll { $0.name.lowercased() == key }
        items.insert(exercise, at: 0)
        saveCustomExercises(items)
    }

    static func loadPresets() -> [WorkoutPreset] {
        if let saved = load([WorkoutPreset].self, fileName: presetsFileName) {
            return saved
        }
        let seeded = [WorkoutPreset.upperB]
        save(seeded, fileName: presetsFileName)
        return seeded
    }

    static func savePresets(_ presets: [WorkoutPreset]) {
        save(presets, fileName: presetsFileName)
    }

    struct DiskStamp: Equatable {
        var history: FileStamp
        var active: FileStamp
        var meta: FileStamp

        struct FileStamp: Equatable {
            var modified: TimeInterval
            var size: Int
        }
    }

    static func stamp() -> DiskStamp {
        DiskStamp(
            history: fileStamp(historyFileName),
            active: fileStamp(activeFileName),
            meta: fileStamp(metaFileName)
        )
    }

    private static func containerURL() -> URL {
        if let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: GymBroSharedConstants.appGroupID
        ) {
            return group
        }
        if !UserDefaults.standard.bool(forKey: "gymbro.loggedAppGroupFallback") {
            UserDefaults.standard.set(true, forKey: "gymbro.loggedAppGroupFallback")
            WorkoutPersistenceLog.appGroupUnavailable()
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func fileStamp(_ fileName: String) -> DiskStamp.FileStamp {
        let values = try? fileURL(fileName: fileName).resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return DiskStamp.FileStamp(
            modified: values?.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0,
            size: values?.fileSize ?? 0
        )
    }

    private static func fileURL(fileName: String) -> URL {
        containerURL().appending(path: fileName)
    }

    private static func load<T: Decodable>(_ type: T.Type, fileName: String) -> T? {
        let url = fileURL(fileName: fileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            WorkoutPersistenceLog.loadFailed(fileName: fileName, error: error)
            return nil
        }
    }

    private static func save<T: Encodable>(_ value: T, fileName: String) {
        let url = fileURL(fileName: fileName)
        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: url, options: [.atomic])
        } catch {
            WorkoutPersistenceLog.saveFailed(fileName: fileName)
        }
    }

    private static func delete(fileName: String) {
        try? FileManager.default.removeItem(at: fileURL(fileName: fileName))
    }
}

enum WorkoutStreakCalculator {
    /// Consecutive finished strength days. Today still counts as open: a streak that
    /// includes yesterday stays alive until the day ends without a workout.
    static func streakDays(
        from history: [WorkoutSession],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let completedDays = Set(
            history
                .filter(\.isStrengthWorkout)
                .compactMap(\.endedAt)
                .map { calendar.startOfDay(for: $0) }
        )
        guard !completedDays.isEmpty else { return 0 }

        var day = calendar.startOfDay(for: now)
        if !completedDays.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }

        var streak = 0
        while completedDays.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}
