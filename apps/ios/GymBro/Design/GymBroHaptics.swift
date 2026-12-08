import UIKit

@MainActor
enum GymBroHaptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()
    private static let select = UISelectionFeedbackGenerator()

    static func prepare() {
        light.prepare()
        medium.prepare()
        soft.prepare()
        rigid.prepare()
        notify.prepare()
        select.prepare()
    }

    static func lightImpact() {
        light.impactOccurred()
    }

    static func mediumImpact() {
        medium.impactOccurred()
    }

    static func softImpact() {
        soft.impactOccurred()
    }

    static func rigidImpact() {
        rigid.impactOccurred()
    }

    static func success() {
        notify.notificationOccurred(.success)
    }

    static func warning() {
        notify.notificationOccurred(.warning)
    }

    static func selection() {
        select.selectionChanged()
    }

    // MARK: - Bro chat

    /// User message landed in the thread.
    static func chatSend() {
        soft.impactOccurred(intensity: 0.85)
        soft.prepare()
    }

    /// Bro started composing a reply.
    static func chatTyping() {
        select.selectionChanged()
        select.prepare()
    }

    /// Bro’s reply appeared.
    static func chatReply() {
        notify.notificationOccurred(.success)
        notify.prepare()
    }

    /// Suggestion / follow-up chip tap.
    static func chatChip() {
        light.impactOccurred(intensity: 0.7)
        light.prepare()
    }

    /// Copy / share confirmations in chat.
    static func chatCopy() {
        select.selectionChanged()
        select.prepare()
    }

    /// Jump-to-latest / scroll chrome.
    static func chatNavigate() {
        soft.impactOccurred(intensity: 0.55)
        soft.prepare()
    }

    static func muscleMapSelect(intensity: Double) {
        _ = intensity
        selection()
    }

    static func muscleBodyFlip() {
        selection()
    }

    static func logSet(comparison: WorkoutExerciseIntel.SetComparison) {
        switch comparison {
        case .personalRecordWeight, .weightUp, .volumeUp:
            success()
            mediumImpact()
        case .repsUp:
            success()
        case .sameAsLast, .firstInWorkout:
            softImpact()
        case .repsDown, .weightDown:
            lightImpact()
        case .firstEver:
            mediumImpact()
        }
    }
}
