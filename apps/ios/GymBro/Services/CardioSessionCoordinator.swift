import CoreLocation
import Foundation
import Observation

@MainActor
@Observable
final class CardioSessionCoordinator {
    private weak var store: WorkoutStore?
    private weak var location: LocationTrackingService?

    func attach(store: WorkoutStore, location: LocationTrackingService) {
        self.store = store
        self.location = location
        location.onLocation = { [weak store] update in
            store?.appendRoutePoint(
                latitude: update.coordinate.latitude,
                longitude: update.coordinate.longitude,
                speedMps: update.speed >= 0 ? update.speed : nil
            )
        }
        syncTracking()
    }

    func syncTracking() {
        guard let store, let location else { return }
        guard let session = store.activeSession,
              session.endedAt == nil,
              session.activityKind.isOutdoor
        else {
            location.stopTracking()
            return
        }

        location.configure(for: session.activityKind)

        if store.workoutMeta.cardioPaused {
            location.pauseTracking()
        } else {
            location.resumeTracking()
        }
    }
}
