import Foundation
import Testing
@testable import GymBro

struct WorkoutFormattingTests {
    @Test func durationFormatsMinutesAndSeconds() {
        #expect(WorkoutFormatting.duration(65) == "1:05")
        #expect(WorkoutFormatting.duration(0) == "0:00")
        #expect(WorkoutFormatting.duration(3600) == "1:00:00")
        #expect(WorkoutFormatting.duration(3661) == "1:01:01")
    }

    @Test func durationNeverShowsNegativeTime() {
        #expect(WorkoutFormatting.duration(-90) == "0:00")
        #expect(WorkoutFormatting.duration(-0.4) == "0:00")
    }

    @Test func durationRoundsToTheNearestSecond() {
        #expect(WorkoutFormatting.duration(59.6) == "1:00")
        #expect(WorkoutFormatting.duration(0.4) == "0:00")
        #expect(WorkoutFormatting.duration(90.2) == "1:30")
    }

    @Test func restDeadlineWaitsOnlyWhileTimeRemains() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        #expect(RestDeadline.wait(until: now.addingTimeInterval(90), now: now) == 90)
        #expect(RestDeadline.wait(until: now, now: now) == nil)
        #expect(RestDeadline.wait(until: now.addingTimeInterval(-2), now: now) == nil)
        let tiny = RestDeadline.wait(until: now.addingTimeInterval(0.2), now: now)
        #expect(abs((tiny ?? -1) - 0.2) < 0.001)
    }

    @Test func weightFormatsWholeAndFractional() {
        #expect(WorkoutFormatting.weight(nil) == "—")
        #expect(WorkoutFormatting.weight(60) == "60 kg")
        #expect(WorkoutFormatting.weight(62.5) == "62.5 kg")
    }

    @Test func distanceFormatsMetersAndKilometers() {
        #expect(WorkoutFormatting.distance(nil) == "—")
        #expect(WorkoutFormatting.distance(0) == "—")
        #expect(WorkoutFormatting.distance(500) == "500 m")
        #expect(WorkoutFormatting.distance(1500) == "1.50 km")
    }

    @Test func exercisePreviewTruncatesWithRemainder() {
        let session = WorkoutSession(
            name: "Push",
            exercises: [
                WorkoutExerciseEntry(name: "Bench"),
                WorkoutExerciseEntry(name: "OHP"),
                WorkoutExerciseEntry(name: "Fly"),
                WorkoutExerciseEntry(name: "Triceps"),
            ]
        )
        #expect(WorkoutFormatting.exercisePreview(of: session, limit: 3) == "Bench · OHP · Fly · +1")
        #expect(WorkoutFormatting.exercisePreview(of: WorkoutSession(name: "Empty")) == L10n.text("No exercises"))
    }

    @Test func paceFromSpeedRejectsCrawl() {
        #expect(WorkoutFormatting.paceFromSpeed(0.1) == "—")
        #expect(WorkoutFormatting.paceFromSpeed(3.33).contains("/km"))
    }
}
