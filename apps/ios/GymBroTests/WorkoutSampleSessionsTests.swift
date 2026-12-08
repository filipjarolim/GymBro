import Foundation
import Testing
@testable import GymBro

struct WorkoutSampleSessionsTests {
    @Test func samplesStayFinishedAndDoNotDuplicate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let first = WorkoutSampleSessions.merging(into: [], now: now, calendar: calendar)
        let second = WorkoutSampleSessions.merging(into: first, now: now, calendar: calendar)
        #expect(first.count == 8)
        #expect(second.count == 8)
        #expect(first.allSatisfy { $0.endedAt != nil })
        #expect(first.allSatisfy { WorkoutAnalytics.volumeKg(of: $0) > 0 || $0.name == "Pull" })
    }

    @Test func benchGetsHeavierAcrossThePushDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let sessions = WorkoutSampleSessions.sessions(now: now, calendar: calendar)
        let benches = sessions.compactMap { session -> Double? in
            session.exercises.first { $0.name == "Bench Press" }?.sets.compactMap(\.weightKg).max()
        }
        #expect(benches == [55, 60, 65, 70])
        let weeks = WorkoutAnalytics.weeklyVolume(from: sessions, weeks: 8, now: now, calendar: calendar)
        #expect(weeks.filter { $0.setCount > 0 }.count >= 4)
    }

    @Test func weightChartZoomsPastTheZeroBaseline() {
        let domain = WorkoutAnalytics.chartDomain(for: [60, 65, 70])
        #expect(domain.lowerBound > 45)
        #expect(domain.lowerBound < 60)
        #expect(domain.upperBound > 70)
        #expect(domain.upperBound < 90)
        #expect(WorkoutAnalytics.chartDomain(for: []).lowerBound == 0)
        #expect(WorkoutAnalytics.chartDomain(for: [.nan, -4]).lowerBound == 0)
    }
}
