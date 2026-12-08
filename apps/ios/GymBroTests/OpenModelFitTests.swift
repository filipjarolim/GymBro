import Testing
@testable import GymBro

struct OpenModelFitTests {
    @Test func eightGigPhonesGetTheLargerModel() {
        #expect(OpenModelFit.prefersLarge(bytes: 8_000_000_000))
        #expect(!OpenModelFit.prefersLarge(bytes: 6_000_000_000))
        #expect(!OpenModelFit.prefersLarge(bytes: OpenModelFit.largeMemoryBytes - 1))
    }
}
