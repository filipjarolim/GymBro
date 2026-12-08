import Foundation
import Observation
import SwiftUI

enum AppTourStep: Int, CaseIterable, Identifiable, Sendable {
    case home
    case journal
    case foodDiary
    case foodSupplements
    case you

    var id: Int { rawValue }

    var tab: GymBroTab {
        switch self {
        case .home: .home
        case .journal: .journal
        case .foodDiary, .foodSupplements: .food
        case .you: .profile
        }
    }

    var foodSection: FoodSection? {
        switch self {
        case .foodDiary: .diary
        case .foodSupplements: .supplements
        default: nil
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .journal: "book.closed.fill"
        case .foodDiary: "carrot.fill"
        case .foodSupplements: "pills.fill"
        case .you: "person.crop.circle.fill"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .home: "Home"
        case .journal: "Journal"
        case .foodDiary: "Food diary"
        case .foodSupplements: "Supplements"
        case .you: "You"
        }
    }

    var caption: LocalizedStringKey {
        switch self {
        case .home:
            "Your day at a glance — stats, quick actions, and a big Start workout button."
        case .journal:
            "History, levels, and stats from every logged set."
        case .foodDiary:
            "Search foods, scan barcodes, and track protein against your training target."
        case .foodSupplements:
            "Creatine, vitamins, and powder — check them off and get reminded on time."
        case .you:
            "Health, reminders, language, and replay this tour anytime."
        }
    }
}

@MainActor
@Observable
final class AppTourController {
    private(set) var isActive = false
    private(set) var step: AppTourStep = .home
    /// +1 advancing, −1 going back (drives overlay slide direction).
    private(set) var stepDirection: Int = 1

    /// Root TabView selection while the tour runs.
    var selectedTab: GymBroTab = .home
    /// Food segment driven by tour steps (and deep links).
    var foodSection: FoodSection = .diary

    func start(replay: Bool = false) {
        if replay {
            GymBroUserPreferences.tourCompleted = false
        }
        stepDirection = 1
        apply(step: .home)
        withAnimation(GymBroMotion.tour) {
            isActive = true
        }
        GymBroHaptics.selection()
    }

    func skip() {
        finish()
    }

    func advance() {
        guard let next = AppTourStep(rawValue: step.rawValue + 1) else {
            finish()
            return
        }
        stepDirection = 1
        withAnimation(GymBroMotion.tourStep) {
            apply(step: next)
        }
        GymBroHaptics.selection()
    }

    func goBack() {
        guard let previous = AppTourStep(rawValue: step.rawValue - 1) else { return }
        stepDirection = -1
        withAnimation(GymBroMotion.tourStep) {
            apply(step: previous)
        }
        GymBroHaptics.softImpact()
    }

    func startIfNeeded() {
        guard GymBroUserPreferences.onboardingCompleted,
              !GymBroUserPreferences.tourCompleted,
              !isActive
        else { return }
        start(replay: false)
    }

    private func apply(step: AppTourStep) {
        self.step = step
        selectedTab = step.tab
        if let section = step.foodSection {
            foodSection = section
        }
    }

    private func finish() {
        withAnimation(GymBroMotion.tour) {
            isActive = false
        }
        GymBroUserPreferences.tourCompleted = true
        GymBroHaptics.success()
    }
}
