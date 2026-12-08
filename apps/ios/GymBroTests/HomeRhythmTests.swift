import SwiftUI
import Testing
@testable import GymBro

struct PhoneFace: Sendable, CustomTestStringConvertible {
    var name: String
    var width: CGFloat
    var height: CGFloat
    var bottomInset: CGFloat

    var testDescription: String { name }
    var available: CGFloat { height - bottomInset }

    static let catalog: [PhoneFace] = [
        PhoneFace(name: "SE portrait", width: 375, height: 667, bottomInset: 49),
        PhoneFace(name: "SE landscape", width: 667, height: 375, bottomInset: 0),
        PhoneFace(name: "mini portrait", width: 375, height: 812, bottomInset: 83),
        PhoneFace(name: "mini landscape", width: 812, height: 375, bottomInset: 21),
        PhoneFace(name: "14 portrait", width: 390, height: 844, bottomInset: 83),
        PhoneFace(name: "14 landscape", width: 844, height: 390, bottomInset: 21),
        PhoneFace(name: "16 portrait", width: 393, height: 852, bottomInset: 83),
        PhoneFace(name: "16 landscape", width: 852, height: 393, bottomInset: 21),
        PhoneFace(name: "pro portrait", width: 402, height: 874, bottomInset: 83),
        PhoneFace(name: "pro landscape", width: 874, height: 402, bottomInset: 21),
        PhoneFace(name: "plus portrait", width: 430, height: 932, bottomInset: 83),
        PhoneFace(name: "plus landscape", width: 932, height: 430, bottomInset: 21),
        PhoneFace(name: "max portrait", width: 440, height: 956, bottomInset: 83),
        PhoneFace(name: "max landscape", width: 956, height: 440, bottomInset: 21),
    ]
}

struct HomeRhythmTests {
    @Test(arguments: PhoneFace.catalog, [DynamicTypeSize.large, .xLarge, .xxxLarge, .accessibility1])
    func everyPhoneEitherFitsOrScrolls(_ face: PhoneFace, type: DynamicTypeSize) {
        let metrics = HomeRhythm.metrics(height: face.available, width: face.width, dynamicType: type)
        if metrics.scrolls {
            #expect(metrics.gap == GymBroSpacing.xs)
            #expect(metrics.tileMinHeight == 0)
        } else {
            let needed = HomeRhythm.contentHeight(metrics, dynamicType: type)
            #expect(needed + HomeRhythm.fitSlack <= face.available + 0.5)
        }
        if type.isAccessibilitySize {
            #expect(metrics.scrolls)
            #expect(metrics.stacksStats)
        }
    }

    @Test func standardAndLargerPhonesStayRoomyInPortrait() {
        let names = ["14 portrait", "16 portrait", "pro portrait", "plus portrait", "max portrait"]
        for face in PhoneFace.catalog where names.contains(face.name) {
            let metrics = HomeRhythm.metrics(height: face.available, width: face.width, dynamicType: .large)
            #expect(metrics.scrolls == false)
            #expect(metrics.oneColumnActions == false)
            #expect(metrics.stacksStats == false)
            #expect(metrics.tileMinHeight == 108)
            #expect(metrics.gap == GymBroSpacing.md)
        }
    }

    @Test func shortPhonesScrollInsteadOfClipping() {
        for face in PhoneFace.catalog where face.name == "SE portrait" || face.name.hasSuffix("landscape") {
            let metrics = HomeRhythm.metrics(height: face.available, width: face.width, dynamicType: .large)
            #expect(metrics.scrolls)
        }
    }

    @Test func narrowWidthUsesOneColumnAndStacksVeryNarrowStats() {
        let narrow = HomeRhythm.metrics(height: 800, width: 350, dynamicType: .large)
        #expect(narrow.oneColumnActions)
        #expect(narrow.stacksStats == false)
        #expect(narrow.horizontalInset == GymBroSpacing.md)

        let squeezed = HomeRhythm.metrics(height: 800, width: 320, dynamicType: .large)
        #expect(squeezed.oneColumnActions)
        #expect(squeezed.stacksStats)
        #expect(squeezed.scrolls)
    }
}
