import Foundation
import Testing
@testable import GymBro

struct WorkoutModelsTests {
    @Test func sessionDurationClampsAndUsesNowWhenActive() {
        let started = Date(timeIntervalSince1970: 1_000)
        let finished = WorkoutSession(
            name: "A",
            startedAt: started,
            endedAt: started.addingTimeInterval(500)
        )
        #expect(finished.duration == 500)

        let inverted = WorkoutSession(
            name: "B",
            startedAt: started.addingTimeInterval(100),
            endedAt: started
        )
        #expect(inverted.duration == 0)
        #expect(inverted.isActive == false)
    }

    @Test func activeSessionHasNilEndedAt() {
        let session = WorkoutSession(name: "Live", startedAt: .now, endedAt: nil)
        #expect(session.isActive)
        #expect(session.isStrengthWorkout)
    }

    @Test func workoutSetDecodesMissingLimbAndEffortAsDefaults() throws {
        let id = UUID()
        let json = """
        {"id":"\(id.uuidString)","reps":8,"completedAt":0}
        """.data(using: .utf8)!
        let set = try JSONDecoder().decode(WorkoutSet.self, from: json)
        #expect(set.reps == 8)
        #expect(set.limbLoad == .bilateral)
        #expect(set.effort == .mid)
        #expect(set.weightKg == nil)
    }

    @Test func setEffortCasesHaveStableRawValues() {
        #expect(SetEffort.warmup.rawValue == "warmup")
        #expect(SetEffort.mid.rawValue == "mid")
        #expect(SetEffort.failure.rawValue == "failure")
        #expect(SetEffort.allCases.count == 3)
    }

    @Test func supplementKindDefaultsUnits() {
        #expect(SupplementKind.creatine.defaultUnit == .grams)
        #expect(SupplementKind.vitaminD.defaultUnit == .iu)
        #expect(SupplementKind.multivitamin.defaultUnit == .servings)
        #expect(SupplementKind.creatine.systemImage == "bolt.fill")
        #expect(!SupplementKind.creatine.systemImage.contains("circle"))
    }

    @Test func entitlementsOfflineFreeKeepsCoreCapabilities() {
        let snap = EntitlementsSnapshot.offlineFree
        #expect(snap.tier == .free)
        #expect(snap.enforcement == false)
        #expect(snap.entitlementSet.contains(GymBroEntitlement.workoutTracking.rawValue))
        #expect(!snap.entitlementSet.contains(GymBroEntitlement.broAIChat.rawValue))
        #expect(snap.limits[GymBroEntitlementLimit.broMessagesPerWeek.rawValue] == 25)
    }

    @Test func broQuotaRemainingClampsAtZero() {
        #expect(BroMessageQuota.remaining(limit: nil) == nil)
        #expect(BroMessageQuota.remaining(limit: GymBroEntitlementLimit.unlimited) == nil)
        #expect(BroMessageQuota.remaining(limit: 0) == 0)
    }
}
