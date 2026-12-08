import Foundation
import HealthKit
import Observation

struct HealthSnapshot: Sendable, Equatable {
    var bodyMassKg: Double?
    var heightCm: Double?
    var steps: Double?
    var activeEnergyKcal: Double?
    var dietaryProteinGrams: Double?
    var dietaryEnergyKcal: Double?

    static let empty = HealthSnapshot()
}

@MainActor
@Observable
final class HealthKitService {
    static let shared = HealthKitService()

    private let store = HKHealthStore()
    private(set) var isAuthorized = false
    private(set) var lastSyncMessage: String?
    private(set) var snapshot = HealthSnapshot.empty

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private init() {
        refreshAuthorizationFlag()
    }

    func refreshAuthorizationFlag() {
        guard isAvailable else {
            isAuthorized = false
            return
        }
        // HK does not expose a reliable aggregate “authorized” for read types; we track opt-in + availability.
        isAuthorized = UserDefaults.standard.bool(forKey: "gymbro.health.enabled") && isAvailable
    }

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [
            HKObjectType.workoutType(),
        ]
        let quantities: [HKQuantityTypeIdentifier] = [
            .stepCount,
            .distanceWalkingRunning,
            .activeEnergyBurned,
            .bodyMass,
            .height,
            .dietaryEnergyConsumed,
            .dietaryProtein,
        ]
        for id in quantities {
            if let type = HKObjectType.quantityType(forIdentifier: id) {
                types.insert(type)
            }
        }
        return types
    }

    private var shareTypes: Set<HKSampleType> {
        var types: Set<HKSampleType> = [
            HKObjectType.workoutType(),
        ]
        for id: HKQuantityTypeIdentifier in [.activeEnergyBurned, .dietaryProtein] {
            if let type = HKObjectType.quantityType(forIdentifier: id) {
                types.insert(type)
            }
        }
        return types
    }

    func requestAuthorization() async {
        guard isAvailable else {
            lastSyncMessage = L10n.text("Health not available on this device.")
            return
        }

        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            UserDefaults.standard.set(true, forKey: "gymbro.health.enabled")
            isAuthorized = true
            lastSyncMessage = L10n.text("Connected to Apple Health.")
            snapshot = await refreshSnapshot()
            GymBroHaptics.success()
        } catch {
            lastSyncMessage = error.localizedDescription
            GymBroHaptics.warning()
        }
    }

    func disableSync() {
        isAuthorized = false
        UserDefaults.standard.set(false, forKey: "gymbro.health.enabled")
        snapshot = .empty
        lastSyncMessage = L10n.text("Health sync turned off.")
    }

    @discardableResult
    func refreshSnapshot() async -> HealthSnapshot {
        guard isAuthorized, isAvailable else {
            snapshot = .empty
            return snapshot
        }
        async let steps = sumToday(identifier: .stepCount, unit: .count())
        async let energy = sumToday(identifier: .activeEnergyBurned, unit: .kilocalorie())
        async let dietaryProtein = sumToday(identifier: .dietaryProtein, unit: .gram())
        async let dietaryEnergy = sumToday(identifier: .dietaryEnergyConsumed, unit: .kilocalorie())
        async let mass = latest(identifier: .bodyMass, unit: .gramUnit(with: .kilo))
        async let height = latest(identifier: .height, unit: .meterUnit(with: .centi))
        let next = HealthSnapshot(
            bodyMassKg: await mass,
            heightCm: await height,
            steps: await steps,
            activeEnergyKcal: await energy,
            dietaryProteinGrams: await dietaryProtein,
            dietaryEnergyKcal: await dietaryEnergy
        )
        snapshot = next
        return next
    }

    func exportSession(_ session: WorkoutSession) async {
        guard isAuthorized, isAvailable, session.endedAt != nil else { return }

        let activityType: HKWorkoutActivityType = {
            switch session.activityKind {
            case .strength: .traditionalStrengthTraining
            case .running: .running
            case .walking: .walking
            case .cycling: .cycling
            }
        }()

        let end = session.endedAt ?? session.startedAt
        var totalDistance: HKQuantity?
        if let meters = session.distanceMeters, meters > 0 {
            totalDistance = HKQuantity(unit: .meter(), doubleValue: meters)
        }

        let workout = HKWorkout(
            activityType: activityType,
            start: session.startedAt,
            end: end,
            workoutEvents: nil,
            totalEnergyBurned: nil,
            totalDistance: totalDistance,
            device: .local(),
            metadata: [HKMetadataKeyExternalUUID: session.id.uuidString]
        )

        do {
            try await store.save(workout)
            lastSyncMessage = L10n.text("Saved “\(session.name)” to Health.")
        } catch {
            lastSyncMessage = L10n.text("Health export failed: \(error.localizedDescription)")
        }
    }

    func writeDietaryProtein(grams: Double, at date: Date = .now) async {
        guard isAuthorized, isAvailable, grams > 0,
              let type = HKQuantityType.quantityType(forIdentifier: .dietaryProtein)
        else { return }
        let sample = HKQuantitySample(
            type: type,
            quantity: HKQuantity(unit: .gram(), doubleValue: grams),
            start: date,
            end: date
        )
        do {
            try await store.save(sample)
        } catch {
            lastSyncMessage = L10n.text("Health export failed: \(error.localizedDescription)")
        }
    }

    func todayStepCount() async -> Double? {
        await sumToday(identifier: .stepCount, unit: .count())
    }

    private func sumToday(identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard isAuthorized,
              let type = HKQuantityType.quantityType(forIdentifier: identifier)
        else { return nil }

        let start = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, stats, _ in
                let value = stats?.sumQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    private func latest(identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard isAuthorized,
              let type = HKQuantityType.quantityType(forIdentifier: identifier)
        else { return nil }

        return await withCheckedContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let query = HKSampleQuery(
                sampleType: type,
                predicate: nil,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                let value = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }
}
