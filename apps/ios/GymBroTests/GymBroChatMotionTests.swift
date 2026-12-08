import Foundation
import Testing
@testable import GymBro

struct GymBroChatMotionTests {
    @Test func proximityGateUsesHysteresis() {
        var gate = GymBroChatMotion.BottomProximityGate()
        #expect(gate.update(distanceFromBottom: 80) == false)
        #expect(gate.update(distanceFromBottom: 130) == true)
        // Still away inside the dead band between hide and show.
        #expect(gate.update(distanceFromBottom: 70) == true)
        #expect(gate.update(distanceFromBottom: 40) == false)
        #expect(gate.update(distanceFromBottom: 100) == false)
    }

    @Test func proximityGateResetClearsAwayState() {
        var gate = GymBroChatMotion.BottomProximityGate()
        #expect(gate.update(distanceFromBottom: 200) == true)
        gate.resetToBottom()
        #expect(gate.isAwayFromBottom == false)
        #expect(gate.update(distanceFromBottom: 60) == false)
    }

    @Test func hideThresholdIsBelowShowThreshold() {
        let gate = GymBroChatMotion.BottomProximityGate()
        #expect(gate.hideThreshold < gate.showThreshold)
    }

    @Test func smootherstepIsClampedAndMonotoneAtEnds() {
        #expect(GymBroChatMotion.smootherstep(-1) == 0)
        #expect(GymBroChatMotion.smootherstep(0) == 0)
        #expect(GymBroChatMotion.smootherstep(1) == 1)
        #expect(GymBroChatMotion.smootherstep(2) == 1)
        #expect(GymBroChatMotion.smootherstep(0.5) > GymBroChatMotion.smootherstep(0.25))
    }

    @Test func bubbleRevealMapsProgressIntoVisibleRange() {
        #expect(GymBroChatMotion.bubbleOpacity(progress: 0) == 0)
        #expect(GymBroChatMotion.bubbleOpacity(progress: 1) == 1)
        #expect(GymBroChatMotion.bubbleScale(progress: 0) < GymBroChatMotion.bubbleScale(progress: 1))
        #expect(GymBroChatMotion.bubbleLift(progress: 0) > GymBroChatMotion.bubbleLift(progress: 1))
        #expect(GymBroChatMotion.bubbleLift(progress: 1) == 0)
    }

    @Test func typingPhasorsStayInUnitInterval() {
        for index in 0 ..< 3 {
            for step in 0 ..< 20 {
                let t = Double(step) * 0.05
                let e = GymBroChatMotion.typingEnvelope(time: t, index: index)
                #expect(e >= 0 && e <= 1)
            }
        }
    }

    @Test func jumpChipSitsInsideBottomFadeBand() {
        #expect(GymBroChatMotion.jumpChipBottom > 24)
        #expect(GymBroChatMotion.jumpChipBottom < GymBroChatMotion.endPad)
        #expect(GymBroChatMotion.bottomFade <= GymBroChatMotion.endPad)
    }
}
