import Foundation

/// Persistent wger exercise ID → muscle group tags (no mock data; filled from wger API).
enum ExerciseMuscleCache {
    private static let fileName = "exercise-muscle-tags.json"
    private static let store = MemoryStore()

    private final class MemoryStore: @unchecked Sendable {
        let lock = NSLock()
        var memory: [Int: [String]]?
    }

    static func groups(forWgerExerciseID id: Int) -> [MuscleGroup] {
        MuscleGroup.fromStored(rawValues: snapshot()[id] ?? [])
    }

    static func store(groups: [MuscleGroup], forWgerExerciseID id: Int) {
        store.lock.lock()
        var map = store.memory ?? loadFromDisk()
        map[id] = groups.map(\.rawValue)
        store.memory = map
        store.lock.unlock()
        save(map)
    }

    private static func snapshot() -> [Int: [String]] {
        store.lock.lock()
        defer { store.lock.unlock() }
        if let memory = store.memory { return memory }
        let loaded = loadFromDisk()
        store.memory = loaded
        return loaded
    }

    private static func fileURL() -> URL {
        if let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: GymBroSharedConstants.appGroupID
        ) {
            return group.appending(path: fileName)
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appending(path: fileName)
    }

    private static func loadFromDisk() -> [Int: [String]] {
        guard let data = try? Data(contentsOf: fileURL()) else { return [:] }
        return (try? JSONDecoder().decode([Int: [String]].self, from: data)) ?? [:]
    }

    private static func save(_ map: [Int: [String]]) {
        guard let data = try? JSONEncoder().encode(map) else { return }
        try? data.write(to: fileURL(), options: [.atomic])
    }
}
