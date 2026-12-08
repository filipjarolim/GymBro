import Testing
@testable import GymBro

struct StageModelTests {
    @Test func attachmentNamesAreUniqueAndStable() {
        let names = StageModel.allCases.map(\.resourceName)
        #expect(Set(names).count == names.count)
        #expect(StageModel.straightBar.resourceName == "stage-straight-bar")
        #expect(StageModel.latBar.resourceName == "stage-lat-bar")
        #expect(StageModel.ankleCuff.resourceName == "stage-ankle-cuff")
    }

    @Test func catalogIsAttachmentsOnly() {
        #expect(StageModel.allCases.allSatisfy { $0.kind == .attachment })
        #expect(StageModel.models(in: .attachment).count == 6)
    }
}
