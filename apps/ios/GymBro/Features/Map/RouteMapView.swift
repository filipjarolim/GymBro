import MapKit
import SwiftUI

struct RouteMapView: View {
    let coordinates: [RouteCoordinate]
    var interactive: Bool = false
    var showsUserLocation: Bool = false
    var followLatest: Bool = false
    var userCoordinate: CLLocationCoordinate2D?

    @State private var position: MapCameraPosition = .automatic
    @State private var userFollowsRoute = true

    private var mapPoints: [CLLocationCoordinate2D] {
        coordinates.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }

    private var focusCoordinate: CLLocationCoordinate2D? {
        mapPoints.last ?? userCoordinate
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Map(position: $position, interactionModes: interactive ? .all : []) {
                if mapPoints.count >= 2 {
                    MapPolyline(coordinates: mapPoints)
                        .stroke(Color.accentColor, lineWidth: 5)
                }
                if let first = mapPoints.first {
                    Marker("Start", systemImage: "flag.checkered", coordinate: first)
                        .tint(.green)
                }
                if let last = mapPoints.last, mapPoints.count > 1 {
                    Marker("Latest", systemImage: "location.fill", coordinate: last)
                        .tint(Color.accentColor)
                }
                if showsUserLocation {
                    UserAnnotation()
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .onAppear { updateCamera(animated: false) }
            .onChange(of: coordinates.count) { _, _ in
                if userFollowsRoute { updateCamera(animated: true) }
            }
            .onChange(of: userCoordinate?.latitude) { _, _ in
                if mapPoints.isEmpty, userFollowsRoute { updateCamera(animated: true) }
            }

            if interactive, followLatest, focusCoordinate != nil {
                Button {
                    userFollowsRoute = true
                    updateCamera(animated: true)
                } label: {
                    Image(systemName: userFollowsRoute ? "location.fill" : "location")
                        .font(.body.weight(.semibold))
                        .padding(10)
                        .glassEffect(.regular, in: .circle)
                }
                .padding(12)
                .accessibilityLabel("Recenter map")
            }
        }
        .onMapCameraChange(frequency: .onEnd) { _ in
            if followLatest {
                userFollowsRoute = false
            }
        }
    }

    private func updateCamera(animated: Bool) {
        guard let focus = focusCoordinate else {
            position = .automatic
            return
        }

        if mapPoints.count >= 2, !followLatest || !userFollowsRoute {
            fitOverview(animated: animated)
            return
        }

        let region = MKCoordinateRegion(
            center: focus,
            latitudinalMeters: 520,
            longitudinalMeters: 520
        )
        if animated {
            withAnimation(.easeInOut(duration: 0.35)) {
                position = .region(region)
            }
        } else {
            position = .region(region)
        }
    }

    private func fitOverview(animated: Bool) {
        guard !mapPoints.isEmpty else { return }
        if mapPoints.count == 1, let only = mapPoints.first {
            position = .region(MKCoordinateRegion(center: only, latitudinalMeters: 500, longitudinalMeters: 500))
            return
        }
        var rect = MKMapRect.null
        for coordinate in mapPoints {
            let point = MKMapPoint(coordinate)
            rect = rect.union(MKMapRect(x: point.x, y: point.y, width: 1, height: 1))
        }
        let padded = rect.insetBy(dx: -rect.size.width * 0.25, dy: -rect.size.height * 0.25)
        position = .rect(padded)
    }
}
