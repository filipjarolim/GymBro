import Foundation

/// User settings stored outside active-workout meta (survives finish/discard).
enum GymBroUserPreferences {
    private static let defaultRestSecondsKey = "gymbro.defaultRestSeconds"
    private static let athleteSexKey = "gymbro.athleteSex"
    private static let onboardingCompletedKey = "gymbro.onboarding.completed"
    private static let tourCompletedKey = "gymbro.tour.completed"
    private static let proteinTargetOverrideKey = "gymbro.food.proteinTarget"
    private static let appearanceKey = "gymbro.appearance"
    private static let blobTintKey = "gymbro.blob.tint"
    private static let blobHatKey = "gymbro.blob.hat"
    private static let blobPeekStretchKey = "gymbro.blob.peekStretch"

    static var athleteSex: AthleteSex? {
        get {
            guard let raw = UserDefaults.gymBro.string(forKey: athleteSexKey) else { return nil }
            return AthleteSex(rawValue: raw)
        }
        set {
            for defaults in UserDefaults.gymBroStores {
                if let newValue {
                    defaults.set(newValue.rawValue, forKey: athleteSexKey)
                } else {
                    defaults.removeObject(forKey: athleteSexKey)
                }
            }
        }
    }

    static var defaultRestSeconds: Int {
        get {
            let stored = UserDefaults.gymBro.integer(forKey: defaultRestSecondsKey)
            if stored == 0 { return 90 }
            return max(30, min(300, stored))
        }
        set {
            UserDefaults.gymBro.set(max(30, min(300, newValue)), forKey: defaultRestSecondsKey)
        }
    }

    static var onboardingCompleted: Bool {
        get { UserDefaults.gymBro.bool(forKey: onboardingCompletedKey) }
        set {
            for defaults in UserDefaults.gymBroStores {
                defaults.set(newValue, forKey: onboardingCompletedKey)
            }
        }
    }

    static var tourCompleted: Bool {
        get { UserDefaults.gymBro.bool(forKey: tourCompletedKey) }
        set {
            for defaults in UserDefaults.gymBroStores {
                defaults.set(newValue, forKey: tourCompletedKey)
            }
        }
    }

    /// Manual protein target in grams. `nil` uses the training/Health suggestion.
    static var proteinTargetOverrideGrams: Double? {
        get {
            let value = UserDefaults.gymBro.double(forKey: proteinTargetOverrideKey)
            return value > 0 ? value : nil
        }
        set {
            for defaults in UserDefaults.gymBroStores {
                if let newValue, newValue > 0 {
                    defaults.set(newValue, forKey: proteinTargetOverrideKey)
                } else {
                    defaults.removeObject(forKey: proteinTargetOverrideKey)
                }
            }
        }
    }

    static var blobTintRaw: String {
        get {
            switch UserDefaults.gymBro.string(forKey: blobTintKey) {
            case "cream": return BroTint.cream.rawValue
            case "gray": return BroTint.gray.rawValue
            case "accent": return BroTint.accent.rawValue
            default: return BroTint.accent.rawValue
            }
        }
        set {
            for defaults in UserDefaults.gymBroStores {
                defaults.set(newValue, forKey: blobTintKey)
            }
        }
    }

    static var blobHatRaw: String {
        get { UserDefaults.gymBro.string(forKey: blobHatKey) ?? BroHat.none.rawValue }
        set {
            for defaults in UserDefaults.gymBroStores {
                defaults.set(newValue, forKey: blobHatKey)
            }
        }
    }

    /// 0 is the normal corner peek. 1 stretches Bro further into that corner.
    static var blobPeekStretch: Double {
        get { min(1, max(0, UserDefaults.gymBro.double(forKey: blobPeekStretchKey))) }
        set {
            let clamped = min(1, max(0, newValue))
            for defaults in UserDefaults.gymBroStores {
                defaults.set(clamped, forKey: blobPeekStretchKey)
            }
        }
    }

    static var appearance: GymBroAppearance {
        get {
            guard let raw = UserDefaults.gymBro.string(forKey: appearanceKey),
                  let value = GymBroAppearance(rawValue: raw)
            else { return .system }
            return value
        }
        set {
            for defaults in UserDefaults.gymBroStores {
                defaults.set(newValue.rawValue, forKey: appearanceKey)
            }
        }
    }

    static func applyDefaultRest(to meta: inout ActiveWorkoutMeta) {
        meta.defaultRestSeconds = defaultRestSeconds
    }
}
