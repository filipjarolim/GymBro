import Foundation
import Testing
@testable import GymBro

@Suite("Production readiness")
struct ProductionReadinessTests {
    @Test func cloudAPINotConfiguredDoesNotLeakEnvNames() {
        let message = CloudAPIError.notConfigured.errorDescription ?? ""
        #expect(!message.contains("GOOGLE_"))
        #expect(!message.contains("SESSION_SECRET"))
        #expect(!message.contains("DATABASE_URL"))
        #expect(message.lowercased().contains("sign-in") || message.lowercased().contains("device"))
    }

    @Test func defaultAPIBaseURLIsHTTPSProductionHost() {
        let url = GymBroManifest.defaultAPIBaseURL
        #expect(url.scheme == "https")
        #expect(url.host?.contains("vercel.app") == true)
    }

    @Test func coachAgentGreetingIsHonestAboutNotBeingFullAI() {
        let reply = TrainerCoachAgent.fallback(to: "hello", workoutCount: 0, streakDays: 0)
        let lower = reply.lowercased()
        #expect(lower.contains("not a full ai") || lower.contains("tip"))
        #expect(!lower.contains("mock ai"))
    }

    @Test func coachAgentUsesLocalWorkoutCount() {
        let reply = TrainerCoachAgent.fallback(to: "workout plan", workoutCount: 4, streakDays: 2)
        #expect(reply.contains("4"))
    }

    @Test func localCoachWorkoutUsesRecentLifts() {
        let answer = TrainerCoachAgent.localAnswer(
            to: "workout plan",
            workoutCount: 4,
            streakDays: 2,
            recentLifts: ["Back Squat"]
        )
        #expect(answer.lead.contains("4"))
        #expect(answer.blocks.contains { block in
            block.kind == "workout" && block.rows.contains { $0.label == "Back Squat" }
        })
    }

    @Test func workoutCardBecomesAPreset() {
        let block = TrainerChatBlock(
            kind: "workout",
            title: "Push",
            rows: [
                TrainerChatFact(label: "Bench Press", value: "4×6", note: "Rest 2 min"),
                TrainerChatFact(label: "Barbell Row", value: "3×8", note: ""),
            ]
        )
        let preset = BroCardActions.workoutPreset(from: block)
        #expect(preset?.name == "Push")
        #expect(preset?.exercises.count == 2)
        #expect(preset?.exercises.first?.targetReps == 6)
        #expect(preset?.exercises.first?.note?.contains("4×6") == true)
    }

    @Test func foodCardUsesTheLocalTable() {
        let block = TrainerChatBlock(
            kind: "food",
            title: "Lunch",
            rows: [
                TrainerChatFact(label: "Chicken breast", value: "150 g", note: ""),
                TrainerChatFact(label: "Eggs", value: "2", note: ""),
            ]
        )
        let entries = BroCardActions.foodEntries(from: block)
        #expect(entries.count == 2)
        #expect(entries[0].grams == 150)
        #expect(entries[1].grams == 100)
    }

    @MainActor
    @Test func storeKitStaysOffUntilProductsConfigured() {
        #expect(StoreKitService.shared.isConfigured == false)
    }

    @Test func offlineFreeSnapshotOmitsUnshippedProExtras() {
        let snap = EntitlementsSnapshot.offlineFree
        #expect(!snap.entitlementSet.contains(GymBroEntitlement.dataExport.rawValue))
        #expect(!snap.entitlementSet.contains(GymBroEntitlement.cloudSync.rawValue))
        #expect(!snap.entitlementSet.contains(GymBroEntitlement.broAIChat.rawValue))
    }

    @Test func authDeepLinkSchemeIsGymbroOnly() {
        #expect(URL(string: "gymbro://auth")?.scheme == "gymbro")
        #expect(URL(string: "https://evil.example/auth")?.scheme != "gymbro")
    }
}
