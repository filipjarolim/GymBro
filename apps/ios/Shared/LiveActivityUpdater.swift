import ActivityKit
import Foundation

enum LiveActivityUpdater {
    static let workoutDeepLink = URL(string: "gymbro://workout")!
    /// HIG: keep Lock Screen summary briefly after the Island dismisses.
    private static let summaryDismissalSeconds: TimeInterval = 20 * 60

    static func refresh(alert: LiveActivityAlertKind = .none) {
        Task { @MainActor in
            guard let session = WorkoutPersistence.loadActive(), session.isActive else {
                await endAllOnMainActor(summarySession: nil)
                return
            }
            await apply(session: session, meta: WorkoutPersistence.loadMeta(), alert: alert)
        }
    }

    static func refresh(
        session: WorkoutSession?,
        meta: ActiveWorkoutMeta,
        alert: LiveActivityAlertKind = .none
    ) {
        Task { @MainActor in
            guard let session, session.isActive else {
                await endAllOnMainActor(summarySession: nil)
                return
            }
            await apply(session: session, meta: meta, alert: alert)
        }
    }

    static func endAll(summarySession: WorkoutSession? = nil) {
        Task { @MainActor in
            await endAllOnMainActor(summarySession: summarySession)
        }
    }

    @MainActor
    private static func apply(
        session: WorkoutSession,
        meta: ActiveWorkoutMeta,
        alert: LiveActivityAlertKind
    ) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let state = makeContentState(session: session, meta: meta)
        let content = ActivityContent(
            state: state,
            staleDate: meta.restEndsAt.map { $0.addingTimeInterval(1) },
            relevanceScore: relevanceScore(for: state, alert: alert)
        )

        for activity in Activity<WorkoutActivityAttributes>.activities {
            if activity.attributes.sessionID != session.id {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }

        for activity in Activity<WorkoutActivityAttributes>.activities {
            guard activity.attributes.sessionID == session.id else { continue }
            if let configuration = alertConfiguration(for: alert) {
                await activity.update(content, alertConfiguration: configuration)
            } else {
                await activity.update(content)
            }
            return
        }

        _ = try? Activity.request(
            attributes: WorkoutActivityAttributes(sessionID: session.id),
            content: content,
            pushType: nil
        )
    }

    @MainActor
    private static func endAllOnMainActor(summarySession: WorkoutSession?) async {
        for activity in Activity<WorkoutActivityAttributes>.activities {
            if let session = summarySession {
                let ended = makeEndedContentState(session: session, previous: activity.content.state)
                let content = ActivityContent(state: ended, staleDate: nil, relevanceScore: 40)
            await activity.end(
                    content,
                    dismissalPolicy: .after(.now.addingTimeInterval(summaryDismissalSeconds))
            )
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private static func alertConfiguration(for alert: LiveActivityAlertKind) -> AlertConfiguration? {
        switch alert {
        case .none, .setLogged:
            return nil
        case .restComplete(let name, let draft):
            return AlertConfiguration(
                title: LocalizedStringResource("Rest complete"),
                body: LocalizedStringResource("\(name) · \(draft)"),
                sound: .default
            )
        }
    }

    /// StandBy / Smart Stack prefer resting activities; rise toward 100 as rest ends.
    private static func relevanceScore(
        for state: WorkoutActivityAttributes.ContentState,
        alert: LiveActivityAlertKind
    ) -> Double {
        if case .restComplete = alert { return 100 }
        guard let restEndsAt = state.restEndsAt, restEndsAt > .now else {
            return 65
        }
        let remaining = restEndsAt.timeIntervalSinceNow
        if remaining <= 15 { return 98 }
        if remaining <= 45 { return 92 }
        return 88
    }

    private static func makeContentState(
        session: WorkoutSession,
        meta: ActiveWorkoutMeta
    ) -> WorkoutActivityAttributes.ContentState {
        let exercise = currentExercise(session: session, meta: meta)
        let index: Int = {
            guard let exercise,
                  let idx = session.exercises.firstIndex(where: { $0.id == exercise.id })
            else { return max(session.exercises.count, 1) }
            return idx + 1
        }()
        let last = exercise?.sets.last
        let lastLabel = last.map {
            WorkoutActivityAttributes.ContentState.formatLoad(weightKg: $0.weightKg, reps: $0.reps)
        }

        return WorkoutActivityAttributes.ContentState(
            workoutName: session.name,
            startedAt: session.startedAt,
            currentExerciseName: exercise?.name ?? session.currentExerciseName,
            currentExerciseSets: exercise?.sets.count ?? 0,
            exerciseIndex: index,
            exerciseCount: session.exercises.count,
            totalSets: session.totalSets,
            volumeKg: volumeKg(in: session),
            restEndsAt: meta.restEndsAt.flatMap { $0 > .now ? $0 : nil },
            draftReps: meta.draftReps,
            draftWeightKg: meta.draftWeightKg,
            draftLimb: meta.draftLimb,
            lastSetLabel: lastLabel,
            isEnded: false,
            durationSeconds: nil
        )
    }

    private static func makeEndedContentState(
        session: WorkoutSession,
        previous: WorkoutActivityAttributes.ContentState
    ) -> WorkoutActivityAttributes.ContentState {
        let endedAt = session.endedAt ?? .now
        let duration = max(0, Int(endedAt.timeIntervalSince(session.startedAt)))
        return WorkoutActivityAttributes.ContentState(
            workoutName: session.name,
            startedAt: session.startedAt,
            currentExerciseName: previous.currentExerciseName,
            currentExerciseSets: previous.currentExerciseSets,
            exerciseIndex: previous.exerciseIndex,
            exerciseCount: session.exercises.count,
            totalSets: session.totalSets,
            volumeKg: volumeKg(in: session),
            restEndsAt: nil,
            draftReps: previous.draftReps,
            draftWeightKg: previous.draftWeightKg,
            draftLimb: previous.draftLimb,
            lastSetLabel: previous.lastSetLabel,
            isEnded: true,
            durationSeconds: duration
        )
    }

    private static func volumeKg(in session: WorkoutSession) -> Double {
        session.exercises.reduce(0.0) { total, entry in
            total + entry.sets.reduce(0.0) { partial, set in
                guard let weight = set.weightKg else { return partial }
                return partial + weight * Double(set.reps)
            }
        }
    }

    private static func currentExercise(
        session: WorkoutSession,
        meta: ActiveWorkoutMeta
    ) -> WorkoutExerciseEntry? {
        if let id = meta.currentExerciseID,
           let match = session.exercises.first(where: { $0.id == id })
        {
            return match
        }
        return session.exercises.last
    }
}
