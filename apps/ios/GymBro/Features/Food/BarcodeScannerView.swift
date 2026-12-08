import AVFoundation
import SwiftUI
import Vision
import QuartzCore

/// Food camera: package barcodes and plate snapshots (AI later). Kept name for call sites.
typealias BarcodeScannerSheet = FoodCameraSheet

enum FoodCameraMode: String, CaseIterable, Identifiable {
    case package
    case plate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .package: L10n.text("Package")
        case .plate: L10n.text("Plate")
        }
    }

    var hint: String {
        switch self {
        case .package: L10n.text("Hold a barcode in view")
        case .plate: L10n.text("Point at food — not hands or the table")
        }
    }

    var systemImage: String {
        switch self {
        case .package: "barcode.viewfinder"
        case .plate: "fork.knife"
        }
    }
}

enum FoodCameraOutcome: Identifiable {
    case product(FoodProduct)
    case photo(id: UUID, data: Data, sight: Data?, hints: [String])

    var id: String {
        switch self {
        case .product(let product): "product:\(product.id)"
        case .photo(let id, _, _, _): "photo:\(id.uuidString)"
        }
    }
}

struct FoodCameraSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.gymBroAccent) private var accent

    var onProduct: ((FoodProduct) -> Void)?
    var onFoodPhoto: ((Data) -> Void)?

    @State private var access: CameraAccess = .checking
    @State private var mode: FoodCameraMode = .package
    @State private var session = FoodCameraSession()
    @State private var typedCode = ""
    @State private var showManualEntry = false
    @State private var isLookingUp = false
    @State private var message: String?
    @State private var phase: CapturePhase = .live
    @State private var pendingBarcode: TrackedBarcode?
    @State private var scanPulse = false
    @State private var scanLine = false
    @State private var dimProgress: CGFloat = 0
    @State private var freezeImage: UIImage?
    @State private var outcome: FoodCameraOutcome?
    @State private var lockTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch access {
            case .checking:
                ProgressView()
                    .tint(.white)
            case .denied:
                deniedBody
            case .granted:
                cameraStack
            }

            if phase == .transitioning {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .task { await requestCamera() }
        .onChange(of: mode) { _, newMode in
            resetTracking()
            session.applyMode(newMode)
        }
        .onChange(of: session.barcode) { _, barcode in
            guard mode == .package, phase == .live || phase == .framed || phase == .locking else { return }
            handleBarcode(barcode)
        }
        .fullScreenCover(item: $outcome) { item in
            switch item {
            case .product(let product):
                NavigationStack {
                    FoodProductDetailView(product: product)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") {
                                    onProduct?(product)
                                    outcome = nil
                                    dismiss()
                                }
                            }
                        }
                }
                .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
            case .photo(_, let data, let sight, let hints):
                FoodCaptureReview(imageData: data, sightData: sight, hints: hints) {
                    onFoodPhoto?(data)
                    outcome = nil
                    dismiss()
                } onRetake: {
                    outcome = nil
                    resumeLive()
                }
            }
        }
        .sheet(isPresented: $showManualEntry) {
            NavigationStack {
                Form {
                    Section {
                        TextField("Barcode number", text: $typedCode)
                            .keyboardType(.numberPad)
                    } footer: {
                        Text("Use this when the code is hard to read.")
                    }
                    if let message {
                        Section {
                            Text(message).foregroundStyle(.red)
                        }
                    }
                }
                .navigationTitle("Barcode")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showManualEntry = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Look up") {
                            Task { await lookUp(typedCode, animated: true) }
                        }
                        .disabled(isLookingUp || typedCode.filter(\.isNumber).count < 8)
                    }
                }
            }
            .presentationDetents([.medium])
            .presentationBackground(.regularMaterial)
        }
    }

    private var cameraStack: some View {
        ZStack {
            FoodCameraPreview(session: session)
                .ignoresSafeArea()

            if let freezeImage {
                Image(uiImage: freezeImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .transition(.opacity)
            }

            VStack(spacing: 0) {
                topChrome
                Spacer()
                bottomChrome
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .ignoresSafeArea()
        .onAppear {
            session.start()
            session.refreshImageOrientation()
            session.applyMode(mode)
            session.setOutlineStyle(phase: phase, accent: UIColor(accent))
        }
        .onChange(of: phase) { _, newPhase in
            session.setOutlineStyle(phase: newPhase, accent: UIColor(accent))
        }
        .onDisappear {
            lockTask?.cancel()
            session.stop()
        }
    }

    private var topChrome: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular, in: .circle)

            Spacer()

            modePicker
                .glassEffect(.regular, in: .capsule)

            Spacer()

            Button {
                showManualEntry = true
            } label: {
                Image(systemName: "keyboard")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular, in: .circle)
            .opacity(mode == .package ? 1 : 0)
            .allowsHitTesting(mode == .package)
        }
        .foregroundStyle(.white)
    }

    private var modePicker: some View {
        HStack(spacing: 0) {
            ForEach(FoodCameraMode.allCases) { item in
                Button {
                    withAnimation(GymBroMotion.sheet) { mode = item }
                    GymBroHaptics.selection()
                } label: {
                    Label(item.title, systemImage: item.systemImage)
                        .labelStyle(.titleAndIcon)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .foregroundStyle(mode == item ? Color.primary : Color.white.opacity(0.85))
                        .background {
                            if mode == item {
                                Capsule()
                                    .fill(.white.opacity(0.92))
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
    }

    private var bottomChrome: some View {
        VStack(spacing: 14) {
            if isLookingUp {
                HStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text("Looking up the product…")
                        .font(.subheadline.weight(.medium))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: .capsule)
                .foregroundStyle(.white)
            } else if let message, phase == .live || phase == .framed {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .foregroundStyle(.white)
            } else {
                Text(liveHint)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .foregroundStyle(.white)
            }

            if mode == .plate {
                Button {
                    Task { await capturePlate() }
                } label: {
                    ZStack {
                        Circle()
                            .strokeBorder(.white.opacity(0.85), lineWidth: 4)
                            .frame(width: 78, height: 78)
                        Circle()
                            .fill(.white)
                            .frame(width: 62, height: 62)
                    }
                    .glassEffect(.regular, in: .circle)
                }
                .buttonStyle(.plain)
                .disabled(phase == .scanning || phase == .transitioning || isLookingUp)
                .accessibilityLabel("Capture food")
            }
        }
    }

    private var deniedBody: some View {
        ContentUnavailableView {
            Label("Camera is off", systemImage: "camera.fill")
        } description: {
            Text("Allow camera access to scan a package or photograph a meal.")
        } actions: {
            Button("Open Settings") {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
            .buttonStyle(.gymBroGlass)
        }
        .foregroundStyle(.white)
        .padding()
    }

    private var liveHint: String {
        switch mode {
        case .package:
            if phase == .locking || phase == .scanning {
                return L10n.text("Keeping lock on the code…")
            }
            return mode.hint
        case .plate:
            switch session.plateStatus {
            case .searching:
                return mode.hint
            case .locked:
                let name = session.foodHint
                if name.isEmpty { return L10n.text("Food locked — tap to capture") }
                return "\(name) — \(L10n.text("tap to capture"))"
            }
        }
    }

    private func handleBarcode(_ barcode: TrackedBarcode?) {
        guard let barcode else {
            // Brief misses while locking must not drop the lock — session keeps the outline glued.
            if phase == .framed || phase == .locking || phase == .scanning {
                return
            }
            pendingBarcode = nil
            return
        }

        if phase == .live {
            pendingBarcode = barcode
            session.pinBarcode(payload: barcode.payload)
            withAnimation(GymBroMotion.phase) { phase = .framed }
            beginLock(on: barcode)
        } else if phase == .framed || phase == .locking {
            if let pending = pendingBarcode, pending.payload != barcode.payload {
                pendingBarcode = barcode
                session.pinBarcode(payload: barcode.payload)
                beginLock(on: barcode)
            } else {
                pendingBarcode = barcode
            }
        }
    }

    private func beginLock(on barcode: TrackedBarcode) {
        lockTask?.cancel()
        session.pinBarcode(payload: barcode.payload)
        withAnimation(GymBroMotion.phase) { phase = .locking }
        withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) {
            scanPulse = true
        }
        GymBroHaptics.selection()
        lockTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            guard pendingBarcode?.payload == barcode.payload || session.barcode?.payload == barcode.payload else { return }
            let live = session.barcode ?? barcode
            await runScanCommit(live)
        }
    }

    @MainActor
    private func runScanCommit(_ barcode: TrackedBarcode) async {
        phase = .scanning
        session.pinBarcode(payload: barcode.payload)
        session.setOutlineStyle(phase: .scanning, accent: UIColor(accent))
        session.flashScanLine()
        GymBroHaptics.softImpact()
        // Keep tracking the same code while the scan flash plays so the outline stays glued.
        try? await Task.sleep(for: .milliseconds(240))
        guard !Task.isCancelled else { return }
        let payload = session.barcode?.payload ?? barcode.payload
        session.pauseScans()
        withAnimation(GymBroMotion.sheet) {
            phase = .transitioning
        }
        await lookUp(payload, animated: false)
    }

    private func capturePlate() async {
        guard phase == .live || phase == .framed else { return }
        phase = .scanning
        scanLine = false
        withAnimation(.easeInOut(duration: 0.45)) {
            scanLine = true
            scanPulse = true
            dimProgress = 0.75
        }
        GymBroHaptics.softImpact()
        try? await Task.sleep(for: .milliseconds(280))
        guard let data = await session.captureJPEG() else {
            message = "Couldn’t take the photo. Try again."
            resumeLive()
            return
        }
        let shot = UIImage(data: data).map { session.stabilizedPhoto($0) }
        freezeImage = shot ?? UIImage(data: data)
        let kept = shot?.jpegData(compressionQuality: 0.9) ?? data
        let sight = session.latestFoodSight()
        withAnimation(GymBroMotion.sheet) {
            phase = .transitioning
        }
        try? await Task.sleep(for: .milliseconds(220))
        GymBroHaptics.success()
        outcome = .photo(id: UUID(), data: kept, sight: sight?.jpeg, hints: sight?.labels ?? [])
    }

    private func lookUp(_ raw: String, animated: Bool) async {
        let digits = raw.filter(\.isNumber)
        guard digits.count >= 8, !isLookingUp else { return }
        isLookingUp = true
        message = nil
        defer { isLookingUp = false }
        do {
            let product = try await OpenFoodFactsAPI.shared.product(barcode: digits)
            if animated {
                withAnimation(GymBroMotion.sheet) { phase = .transitioning }
                try? await Task.sleep(for: .milliseconds(180))
            }
            GymBroHaptics.success()
            showManualEntry = false
            outcome = .product(product)
        } catch {
            message = "No packaged food for that barcode. Try another side of the package."
            resumeLive()
        }
    }

    private func resumeLive() {
        lockTask?.cancel()
        freezeImage = nil
        pendingBarcode = nil
        scanPulse = false
        scanLine = false
        dimProgress = mode == .plate ? 0.35 : 0
        withAnimation(GymBroMotion.sheet) {
            phase = .live
        }
        session.applyMode(mode)
        session.setOutlineStyle(phase: .live, accent: UIColor(accent))
        session.allowAnotherScan()
    }

    private func resetTracking() {
        lockTask?.cancel()
        pendingBarcode = nil
        message = nil
        freezeImage = nil
        scanPulse = false
        scanLine = false
        dimProgress = mode == .plate ? 0.35 : 0
        phase = .live
        session.applyMode(mode)
        session.setOutlineStyle(phase: .live, accent: UIColor(accent))
        session.allowAnotherScan()
    }

    private func requestCamera() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            access = .granted
        case .notDetermined:
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            access = allowed ? .granted : .denied
        default:
            access = .denied
        }
    }
}

private enum CameraAccess {
    case checking
    case granted
    case denied
}

private enum CapturePhase {
    case live
    case framed
    case locking
    case scanning
    case transitioning
}

private enum PlateTrackStatus: Equatable {
    case searching
    case locked
}

private struct TrackedBarcode: Equatable, Identifiable {
    var id: String { payload }
    var payload: String
    var outline: TrackedOutline
}

/// Polygon already projected into the preview layer. Corners are layer points (not Vision space).
private struct TrackedOutline: Equatable, Identifiable {
    var id: String
    /// Ring in preview-layer coordinates (same space as `AVCaptureVideoPreviewLayer`).
    var layerPoints: [CGPoint]

    static let fallbackPlate = TrackedOutline(
        id: "fallback-plate",
        layerPoints: []
    )

    func padded(_ factor: CGFloat) -> TrackedOutline {
        guard layerPoints.count >= 3 else { return self }
        let mid = TrackedOutline.centroid(layerPoints)
        let expanded = layerPoints.map { point in
            CGPoint(
                x: mid.x + (point.x - mid.x) * factor,
                y: mid.y + (point.y - mid.y) * factor
            )
        }
        return TrackedOutline(id: id, layerPoints: expanded)
    }

    func points(in size: CGSize) -> [CGPoint] {
        if layerPoints.isEmpty {
            let insetX = size.width * 0.12
            let insetY = size.height * 0.22
            return [
                CGPoint(x: insetX, y: insetY),
                CGPoint(x: size.width - insetX, y: insetY),
                CGPoint(x: size.width - insetX, y: size.height * 0.64),
                CGPoint(x: insetX, y: size.height * 0.64),
            ]
        }
        return layerPoints
    }

    static func path(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }

    static func bounds(_ points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .zero }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in points.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    static func centroid(_ points: [CGPoint]) -> CGPoint {
        let total = points.reduce(into: CGPoint.zero) { partial, point in
            partial.x += point.x
            partial.y += point.y
        }
        let count = CGFloat(max(points.count, 1))
        return CGPoint(x: total.x / count, y: total.y / count)
    }

    /// Keeps corner identity for quads; resamples denser rings for food silhouettes.
    static func smoothed(from previous: [CGPoint]?, to next: [CGPoint], amount: CGFloat) -> [CGPoint] {
        guard next.count >= 3 else { return next }
        if next.count == 4, let previous, previous.count == 4 {
            return zip(previous, next).map { a, b in
                CGPoint(x: a.x + (b.x - a.x) * amount, y: a.y + (b.y - a.y) * amount)
            }
        }
        let count = min(max(next.count, 12), 28)
        let target = resample(next, count: count)
        guard let previous, previous.count >= 3 else { return target }
        let source = resample(previous, count: count)
        return zip(source, target).map { a, b in
            CGPoint(x: a.x + (b.x - a.x) * amount, y: a.y + (b.y - a.y) * amount)
        }
    }


    /// Keep corner identity across frames so a locked barcode does not “swap corners” and jump.
    static func alignQuad(previous: [CGPoint]?, next: [CGPoint]) -> [CGPoint] {
        guard next.count == 4 else { return next }
        guard let previous, previous.count == 4 else {
            return orderedClockwise(next)
        }
        var remaining = Array(0..<4)
        var aligned = [CGPoint](repeating: .zero, count: 4)
        for (index, point) in previous.enumerated() {
            var bestOffset = 0
            var bestDistance = CGFloat.greatestFiniteMagnitude
            for (offset, candidateIndex) in remaining.enumerated() {
                let candidate = next[candidateIndex]
                let distance = hypot(point.x - candidate.x, point.y - candidate.y)
                if distance < bestDistance {
                    bestDistance = distance
                    bestOffset = offset
                }
            }
            let chosen = remaining.remove(at: bestOffset)
            aligned[index] = next[chosen]
        }
        return aligned
    }

    static func orderedClockwise(_ corners: [CGPoint]) -> [CGPoint] {
        guard corners.count == 4 else { return corners }
        let sorted = corners.sorted { a, b in
            if abs(a.y - b.y) > 2 { return a.y < b.y }
            return a.x < b.x
        }
        let top = Array(sorted.prefix(2)).sorted { $0.x < $1.x }
        let bottom = Array(sorted.suffix(2)).sorted { $0.x < $1.x }
        return [top[0], top[1], bottom[1], bottom[0]]
    }

    static func resample(_ points: [CGPoint], count: Int) -> [CGPoint] {
        guard points.count >= 2, count >= 3 else { return points }
        var ring = points
        if let first = ring.first, let last = ring.last, hypot(first.x - last.x, first.y - last.y) > 0.0001 {
            ring.append(first)
        }
        var lengths: [CGFloat] = [0]
        for index in 1 ..< ring.count {
            let delta = hypot(ring[index].x - ring[index - 1].x, ring[index].y - ring[index - 1].y)
            lengths.append(lengths[index - 1] + delta)
        }
        let total = lengths.last ?? 0
        guard total > 0.0001 else { return Array(points.prefix(count)) }
        var result: [CGPoint] = []
        result.reserveCapacity(count)
        for step in 0 ..< count {
            let target = total * CGFloat(step) / CGFloat(count)
            var index = 1
            while index < lengths.count, lengths[index] < target { index += 1 }
            let lower = max(index - 1, 0)
            let upper = min(index, ring.count - 1)
            let span = max(lengths[upper] - lengths[lower], 0.0001)
            let t = (target - lengths[lower]) / span
            let a = ring[lower]
            let b = ring[upper]
            result.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
        }
        return result
    }
}

/// Geometry + temporal filters for barcode quads and food silhouettes.
private enum OutlineMath {
    // MARK: - Basic geometry

    /// Shoelace formula: A = 1/2 |Σ(xᵢyᵢ₊₁ − xᵢ₊₁yᵢ)|
    static func polygonArea(_ points: [CGPoint]) -> CGFloat {
        guard points.count >= 3 else { return 0 }
        var sum: CGFloat = 0
        let n = points.count
        for i in 0 ..< n {
            let a = points[i]
            let b = points[(i + 1) % n]
            sum += a.x * b.y - b.x * a.y
        }
        return abs(sum) * 0.5
    }

    static func perimeter(_ points: [CGPoint]) -> CGFloat {
        guard points.count >= 2 else { return 0 }
        var length: CGFloat = 0
        for i in 0 ..< points.count {
            let a = points[i]
            let b = points[(i + 1) % points.count]
            length += hypot(a.x - b.x, a.y - b.y)
        }
        return length
    }

    /// Isoperimetric quotient Q = 4πA / P² ∈ (0, 1]; circle → 1.
    static func compactness(_ points: [CGPoint]) -> CGFloat {
        let area = polygonArea(points)
        let peri = perimeter(points)
        guard area > 1, peri > 1 else { return 0 }
        return min(1, (4 * .pi * area) / (peri * peri))
    }

    /// Axis-aligned aspect of the bounding box, shorter/longer ∈ (0, 1].
    static func boxAspect(_ points: [CGPoint]) -> CGFloat {
        let b = TrackedOutline.bounds(points)
        let w = max(b.width, 1)
        let h = max(b.height, 1)
        return min(w, h) / max(w, h)
    }

    /// Gaussian falloff from frame center: exp(−d² / (2σ²)), σ = 0.28 of half-diagonal.
    static func centerBias(centroid: CGPoint, in size: CGSize) -> CGFloat {
        guard size.width > 1, size.height > 1 else { return 0 }
        let cx = size.width * 0.5
        let cy = size.height * 0.42 // food usually sits slightly above true center
        let dx = (centroid.x - cx) / size.width
        let dy = (centroid.y - cy) / size.height
        let d2 = dx * dx + dy * dy
        let sigma: CGFloat = 0.28
        return CGFloat(exp(-Double(d2) / (2 * Double(sigma * sigma))))
    }

    /// Intersection-over-union of axis-aligned bounds.
    static func iou(_ a: [CGPoint], _ b: [CGPoint]) -> CGFloat {
        let ra = TrackedOutline.bounds(a)
        let rb = TrackedOutline.bounds(b)
        let inter = ra.intersection(rb)
        guard !inter.isNull else { return 0 }
        let interArea = inter.width * inter.height
        let union = ra.width * ra.height + rb.width * rb.height - interArea
        guard union > 1 else { return 0 }
        return interArea / union
    }

    // MARK: - Perspective quad

    /// Reject crossed / concave barcode quads (diagonal intersection test).
    static func isConvexQuad(_ q: [CGPoint]) -> Bool {
        guard q.count == 4 else { return false }
        var sign: CGFloat = 0
        for i in 0 ..< 4 {
            let a = q[i]
            let b = q[(i + 1) % 4]
            let c = q[(i + 2) % 4]
            let cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
            if abs(cross) < 1e-4 { continue }
            if sign == 0 { sign = cross > 0 ? 1 : -1 }
            else if (cross > 0 ? 1 : -1) != Int(sign) { return false }
        }
        return polygonArea(q) > 40
    }

    /// Soft-project a noisy quad toward a parallelogram: midpoints of diagonals should coincide.
    /// M = 0.5*(A+C) ≈ 0.5*(B+D); pull corners halfway toward that constraint.
    static func parallelogramRelax(_ q: [CGPoint], strength: CGFloat = 0.35) -> [CGPoint] {
        guard q.count == 4 else { return q }
        let midAC = CGPoint(x: (q[0].x + q[2].x) * 0.5, y: (q[0].y + q[2].y) * 0.5)
        let midBD = CGPoint(x: (q[1].x + q[3].x) * 0.5, y: (q[1].y + q[3].y) * 0.5)
        let target = CGPoint(x: (midAC.x + midBD.x) * 0.5, y: (midAC.y + midBD.y) * 0.5)
        let dAC = CGPoint(x: target.x - midAC.x, y: target.y - midAC.y)
        let dBD = CGPoint(x: target.x - midBD.x, y: target.y - midBD.y)
        var out = q
        out[0] = CGPoint(x: q[0].x + dAC.x * strength, y: q[0].y + dAC.y * strength)
        out[2] = CGPoint(x: q[2].x + dAC.x * strength, y: q[2].y + dAC.y * strength)
        out[1] = CGPoint(x: q[1].x + dBD.x * strength, y: q[1].y + dBD.y * strength)
        out[3] = CGPoint(x: q[3].x + dBD.x * strength, y: q[3].y + dBD.y * strength)
        return out
    }

    /// One-Euro filter style cutoff: α = 1 / (1 + τ/Δt), τ = 1/(2π·f_c), f_c = f_min + β·|speed|.
    static func adaptiveAlpha(speed: CGFloat, dt: CFTimeInterval, fMin: CGFloat = 1.2, beta: CGFloat = 0.018) -> CGFloat {
        let safeDt = max(dt, 1.0 / 120.0)
        let cutoff = fMin + beta * speed
        let tau = 1.0 / (2.0 * .pi * max(cutoff, 0.01))
        return CGFloat(1.0 / (1.0 + tau / safeDt))
    }

    static func lerp(_ a: CGPoint, _ b: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    static func meanSpeed(from previous: [CGPoint], to next: [CGPoint], dt: CFTimeInterval) -> CGFloat {
        guard previous.count == next.count, previous.count >= 1, dt > 0 else { return 0 }
        var sum: CGFloat = 0
        for (a, b) in zip(previous, next) {
            sum += hypot(a.x - b.x, a.y - b.y)
        }
        return (sum / CGFloat(previous.count)) / CGFloat(dt)
    }

    // MARK: - Chaikin corner-cutting (food silhouette smoothing)

    /// One Chaikin iteration: Qᵢ = ¾Pᵢ + ¼Pᵢ₊₁, Rᵢ = ¼Pᵢ + ¾Pᵢ₊₁
    static func chaikin(_ points: [CGPoint], iterations: Int = 1) -> [CGPoint] {
        guard points.count >= 3, iterations > 0 else { return points }
        var current = points
        for _ in 0 ..< iterations {
            var next: [CGPoint] = []
            next.reserveCapacity(current.count * 2)
            for i in 0 ..< current.count {
                let p0 = current[i]
                let p1 = current[(i + 1) % current.count]
                next.append(CGPoint(x: 0.75 * p0.x + 0.25 * p1.x, y: 0.75 * p0.y + 0.25 * p1.y))
                next.append(CGPoint(x: 0.25 * p0.x + 0.75 * p1.x, y: 0.25 * p0.y + 0.75 * p1.y))
            }
            current = next
        }
        return current
    }

    /// Composite food likelihood from classification + geometry in Vision-normalized space.
    /// S = w_c·classify + w_g·compactness + w_a·aspectFit + w_z·centerBias + w_s·sizeFit
    static func foodCompositeScore(
        classify: Float,
        visionPoints: [CGPoint],
        frameSize: CGSize
    ) -> Float {
        let layerish = visionPoints.map { CGPoint(x: $0.x * frameSize.width, y: (1 - $0.y) * frameSize.height) }
        let compact = compactness(layerish)
        let aspect = boxAspect(layerish)
        // Plates/bowls tend toward rounder (compact↑) and mid aspect; elongated phones score low.
        let aspectFit = exp(-pow(Double(aspect - 0.72), 2) / (2 * 0.18 * 0.18))
        let center = centerBias(centroid: TrackedOutline.centroid(layerish), in: frameSize)
        let area = polygonArea(layerish)
        let frameArea = max(frameSize.width * frameSize.height, 1)
        let frac = area / frameArea
        // Prefer ~4%–45% of frame; soft Gaussian around 18%.
        let sizeFit = exp(-pow(Double(frac - 0.18), 2) / (2 * 0.12 * 0.12))

        let s =
            1.15 * Double(classify) +
            0.85 * Double(compact) +
            0.55 * aspectFit +
            0.70 * Double(center) +
            0.50 * sizeFit
        return Float(s)
    }
}

/// Constant-velocity tracker for a 4-corner barcode quad (screen space).
/// State per corner: position + velocity. Prediction: x̂ = x + v·Δt
private final class QuadMotionFilter {
    private var positions: [CGPoint] = []
    private var velocities: [CGPoint] = []
    private var lastTime: CFTimeInterval = 0

    var hasState: Bool { positions.count == 4 }

    func reset() {
        positions = []
        velocities = []
        lastTime = 0
    }

    /// Observe a new aligned quad. Returns filtered corners.
    func observe(_ corners: [CGPoint], now: CFTimeInterval, locked: Bool) -> [CGPoint] {
        guard corners.count == 4 else { return corners }
        defer { lastTime = now }

        if positions.count != 4 {
            positions = corners
            velocities = Array(repeating: .zero, count: 4)
            return corners
        }

        let dt = lastTime > 0 ? max(now - lastTime, 1.0 / 120.0) : 1.0 / 60.0
        var filtered: [CGPoint] = []
        filtered.reserveCapacity(4)
        var newVel: [CGPoint] = []

        for i in 0 ..< 4 {
            let measured = corners[i]
            let predicted = CGPoint(
                x: positions[i].x + velocities[i].x * CGFloat(dt),
                y: positions[i].y + velocities[i].y * CGFloat(dt)
            )
            let speed = hypot(measured.x - positions[i].x, measured.y - positions[i].y) / CGFloat(dt)
            // Locked: trust measurement more (α→1) so outline sticks to the moving code.
            let baseAlpha = OutlineMath.adaptiveAlpha(speed: speed, dt: dt, fMin: locked ? 2.8 : 1.0, beta: locked ? 0.04 : 0.015)
            let alpha = locked ? max(baseAlpha, 0.85) : baseAlpha
            let blended = OutlineMath.lerp(predicted, measured, t: alpha)
            // Velocity EMA: v ← (1−β)v + β·(x−x_prev)/Δt
            let beta: CGFloat = locked ? 0.55 : 0.35
            let inst = CGPoint(
                x: (blended.x - positions[i].x) / CGFloat(dt),
                y: (blended.y - positions[i].y) / CGFloat(dt)
            )
            let v = CGPoint(
                x: velocities[i].x * (1 - beta) + inst.x * beta,
                y: velocities[i].y * (1 - beta) + inst.y * beta
            )
            // Clamp absurd velocities (px/s)
            let vmax: CGFloat = 2_400
            let mag = hypot(v.x, v.y)
            let clamped = mag > vmax ? CGPoint(x: v.x * vmax / mag, y: v.y * vmax / mag) : v
            newVel.append(clamped)
            filtered.append(blended)
        }

        // Perspective soft constraint after filter.
        let relaxed = OutlineMath.parallelogramRelax(filtered, strength: locked ? 0.22 : 0.4)
        positions = OutlineMath.isConvexQuad(relaxed) ? relaxed : filtered
        velocities = newVel
        return positions
    }

    /// Coast on velocity when detection drops: x̂ₜ = x + v·Δt
    func predict(now: CFTimeInterval) -> [CGPoint]? {
        guard positions.count == 4, lastTime > 0 else { return nil }
        let dt = max(now - lastTime, 0)
        guard dt > 0, dt < 0.55 else { return positions }
        var coast: [CGPoint] = []
        for i in 0 ..< 4 {
            // Slight velocity decay so coast doesn’t fly away: v' = v·e^(−λΔt)
            let decay = CGFloat(exp(-3.5 * dt))
            coast.append(CGPoint(
                x: positions[i].x + velocities[i].x * CGFloat(dt) * decay,
                y: positions[i].y + velocities[i].y * CGFloat(dt) * decay
            ))
        }
        positions = coast
        lastTime = now
        return coast
    }
}

/// Maps Vision’s oriented, bottom-left normalized space into the live preview layer.
private enum VisionPreviewMapper {
    @MainActor
    static func interfaceOrientation() -> UIInterfaceOrientation {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first?.effectiveGeometry.interfaceOrientation ?? .portrait
    }

    static func imageOrientation(
        for interface: UIInterfaceOrientation,
        camera position: AVCaptureDevice.Position
    ) -> CGImagePropertyOrientation {
        let back = position != .front
        switch interface {
        case .portrait: return back ? .right : .leftMirrored
        case .portraitUpsideDown: return back ? .left : .rightMirrored
        case .landscapeLeft: return back ? .up : .downMirrored
        case .landscapeRight: return back ? .down : .upMirrored
        default: return back ? .right : .leftMirrored
        }
    }

    /// Vision point → preview-layer point. Vision uses bottom-left origin in the oriented image.
    static func layerPoint(
        fromVision vision: CGPoint,
        orientation: CGImagePropertyOrientation,
        previewLayer: AVCaptureVideoPreviewLayer
    ) -> CGPoint {
        let orientedTopLeft = CGPoint(x: vision.x, y: 1 - vision.y)
        let device = captureDevicePoint(fromOrientedTopLeft: orientedTopLeft, orientation: orientation)
        return previewLayer.layerPointConverted(fromCaptureDevicePoint: device)
    }

    /// Undo the EXIF orientation Vision applied, back to sensor / capture-device space (top-left origin).
    static func captureDevicePoint(
        fromOrientedTopLeft point: CGPoint,
        orientation: CGImagePropertyOrientation
    ) -> CGPoint {
        switch orientation {
        case .up, .upMirrored:
            return point
        case .down, .downMirrored:
            return CGPoint(x: 1 - point.x, y: 1 - point.y)
        case .left, .leftMirrored:
            // Buffer was rotated 90° CCW for analysis.
            return CGPoint(x: 1 - point.y, y: point.x)
        case .right, .rightMirrored:
            // Buffer was rotated 90° CW for analysis (typical portrait + back camera).
            return CGPoint(x: point.y, y: 1 - point.x)
        @unknown default:
            return point
        }
    }
}

private struct FoodCaptureReview: View {
    let imageData: Data
    var sightData: Data?
    var hints: [String] = []
    var onKeep: () -> Void
    var onRetake: () -> Void

    @Environment(FoodDiaryStore.self) private var diary
    @Environment(WorkoutStore.self) private var workouts
    @State private var summary = ""
    @State private var rows: [PlatePortionDraft] = []
    @State private var meal = MealSlot.suggested()
    @State private var isReading = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if let image = UIImage(data: sightData ?? imageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .padding(20)
                        .overlay {
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
                                .padding(20)
                        }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 12) {
                    if isReading {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(caption)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    if rows.isEmpty, !isReading, GymBroIntelligence.supportsPlatePhotos {
                        Button(L10n.text("Read again")) {
                            Task { await readPlate() }
                        }
                        .buttonStyle(.gymBroGlass)
                    }
                    if !rows.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(MealSlot.allCases) { slot in
                                    Button(slot.title) { meal = slot }
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(meal == slot ? .black : .white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(meal == slot ? Color.white : Color.white.opacity(0.16), in: Capsule())
                                }
                            }
                        }
                        Text(totals)
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        ScrollView {
                            VStack(spacing: 8) {
                                ForEach($rows) { $row in
                                    PlatePortionRow(row: $row) {
                                        rows.removeAll { $0.id == row.id }
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 220)
                    }
                    HStack(spacing: 12) {
                        Button("Retake", action: onRetake)
                            .buttonStyle(.gymBro)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .glassEffect(.regular, in: .rect(cornerRadius: 16))
                        if !rows.isEmpty {
                            Button(L10n.text("Log plate")) {
                                let items = rows.map { row -> SmartFoodItem in
                                    var item = row.logged
                                    item.meal = meal.rawValue
                                    return item
                                }
                                workouts.logSmartFood(items, into: diary)
                                onKeep()
                            }
                            .buttonStyle(.gymBroGlass)
                        } else {
                            Button("Keep photo", action: onKeep)
                                .buttonStyle(.gymBroGlass)
                        }
                    }
                }
                .padding(20)
            }
            .task { await readPlate() }
            .navigationTitle("Food photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onRetake)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private var caption: String {
        if isReading { return L10n.text("Reading the plate on this iPhone…") }
        if !summary.isEmpty { return summary }
        if !GymBroIntelligence.supportsPlatePhotos {
            return GymBroIntelligence.plateBlockedDetail
        }
        return L10n.text("Couldn’t read foods in this photo.")
    }

    private var totals: String {
        let foods = rows.map(\.logged)
        let kcal = Int(foods.reduce(0) { $0 + $1.calories }.rounded())
        let protein = Int(foods.reduce(0) { $0 + $1.protein }.rounded())
        let carbs = Int(foods.reduce(0) { $0 + $1.carbs }.rounded())
        let fat = Int(foods.reduce(0) { $0 + $1.fat }.rounded())
        return "\(kcal) kcal · P \(protein) · C \(carbs) · F \(fat)"
    }

    private func readPlate() async {
        guard GymBroIntelligence.supportsPlatePhotos else { return }
        isReading = true
        summary = ""
        rows = []
        if let sightData, let sight = UIImage(data: sightData),
           let plate = await GymBroIntelligence.readPlate(sight, hints: hints) {
            summary = plate.summary
            rows = plate.foods.map(PlatePortionDraft.init)
        } else if let image = UIImage(data: imageData),
                  let plate = await GymBroIntelligence.readPlate(image, hints: hints) {
            summary = plate.summary
            rows = plate.foods.map(PlatePortionDraft.init)
        }
        if rows.count == 1, FoodStaples.match(rows[0].item.name) == nil {
            for hint in hints {
                if let staple = FoodStaples.match(hint) {
                    rows[0].item.name = staple.name
                    break
                }
            }
        }
        if let slot = rows.first.flatMap({ MealSlot(rawValue: $0.item.meal.lowercased()) }) {
            meal = slot
        }
        isReading = false
    }
}

private struct PlatePortionDraft: Identifiable {
    let id = UUID()
    var item: SmartFoodItem
    var grams: Double

    init(_ item: SmartFoodItem) {
        self.item = item
        grams = min(max(item.grams, 10), 1500)
    }

    var logged: SmartFoodItem {
        let portion = min(max(grams, 10), 1500)
        var copy = item
        copy.grams = portion
        if let staple = FoodStaples.match(item.name) {
            let nutrients = FoodStaples.portion(staple, grams: portion)
            copy.name = staple.name
            copy.calories = nutrients.calories ?? 0
            copy.protein = nutrients.protein ?? 0
            copy.carbs = nutrients.carbs ?? 0
            copy.fat = nutrients.fat ?? 0
            copy.fiber = nutrients.fiber ?? 0
        } else {
            let ratio = portion / max(item.grams, 1)
            copy.calories = item.calories * ratio
            copy.protein = item.protein * ratio
            copy.carbs = item.carbs * ratio
            copy.fat = item.fat * ratio
            copy.fiber = item.fiber * ratio
        }
        return copy
    }
}

private struct PlatePortionRow: View {
    @Binding var row: PlatePortionDraft
    var onRemove: () -> Void

    var body: some View {
        let food = row.logged
        let fromTable = FoodStaples.match(food.name) != nil
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                TextField(L10n.text("Food"), text: $row.item.name)
                    .textFieldStyle(.plain)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .submitLabel(.done)
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.7))
            }
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Int(food.calories.rounded())) kcal · P \(Int(food.protein.rounded())) · C \(Int(food.carbs.rounded())) · F \(Int(food.fat.rounded()))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.75))
                    Text(fromTable ? L10n.text("Food table") : L10n.text("Estimate"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer(minLength: 4)
                Text("\(Int(row.grams.rounded())) g")
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
            }
            Slider(value: $row.grams, in: 10...800, step: 5)
                .tint(.white)
        }
    }
}

private struct FoodCameraPreview: UIViewRepresentable {
    let session: FoodCameraSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoPreviewLayer.session = session.captureSession
        session.attachPreview(view)
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.videoPreviewLayer.session !== session.captureSession {
            uiView.videoPreviewLayer.session = session.captureSession
        }
        session.attachPreview(uiView)
    }
}

/// Camera preview plus outline layers. Outline sits on a sibling layer so video gravity never skews it;
/// points still come from `transformedMetadataObject` in preview-layer space (frame == bounds).
private final class PreviewView: UIView {
    let videoPreviewLayer = AVCaptureVideoPreviewLayer()

    private let videoHost = UIView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let blurMask = CALayer()
    private var selectionShown = false
    private let overlayHost = CALayer()
    private let dimLayer = CAShapeLayer()
    private let strokeLayer = CAShapeLayer()
    private let scanLayer = CAShapeLayer()
    private var lastPoints: [CGPoint] = []
    private var displayLink: CADisplayLink?
    private var holdingFood = false
    private var plant: CGPoint?
    private var liveCentroid: CGPoint?
    private let lockZoom: CGFloat = 1.56
    private var targetOffset: CGPoint = .zero
    private var lockOffset: CGPoint = .zero
    private var lockVelocity: CGPoint = .zero
    private var zoom: CGFloat = 1
    private var zoomVelocity: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
        videoHost.isUserInteractionEnabled = false
        videoHost.clipsToBounds = true
        addSubview(videoHost)
        videoPreviewLayer.videoGravity = .resizeAspectFill
        videoHost.layer.addSublayer(videoPreviewLayer)

        blurView.isUserInteractionEnabled = false
        blurView.alpha = 0
        addSubview(blurView)
        blurMask.contentsGravity = .resize
        blurView.layer.mask = blurMask

        dimLayer.fillRule = .evenOdd
        dimLayer.fillColor = UIColor.black.withAlphaComponent(0.18).cgColor
        strokeLayer.fillColor = UIColor.clear.cgColor
        strokeLayer.strokeColor = UIColor.white.cgColor
        strokeLayer.lineWidth = 2.5
        strokeLayer.lineJoin = .round
        strokeLayer.lineCap = .round
        strokeLayer.shadowOpacity = 0.45
        strokeLayer.shadowRadius = 6
        strokeLayer.shadowOffset = .zero
        scanLayer.fillColor = UIColor.clear.cgColor
        scanLayer.strokeColor = UIColor.white.cgColor
        scanLayer.lineWidth = 3
        scanLayer.lineCap = .round
        scanLayer.opacity = 0
        overlayHost.addSublayer(dimLayer)
        overlayHost.addSublayer(strokeLayer)
        overlayHost.addSublayer(scanLayer)
        layer.addSublayer(overlayHost)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            displayLink?.invalidate()
            displayLink = nil
        } else if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(stepLock))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        videoHost.bounds = bounds
        videoHost.center = center
        videoPreviewLayer.frame = videoHost.bounds
        blurView.bounds = bounds
        blurView.center = center
        blurMask.frame = bounds
        overlayHost.bounds = bounds
        overlayHost.position = center
        overlayHost.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        dimLayer.frame = overlayHost.bounds
        strokeLayer.frame = overlayHost.bounds
        scanLayer.frame = overlayHost.bounds
        applyLockTransform()
        if !lastPoints.isEmpty {
            apply(points: lastPoints, animated: false)
        }
    }

    func setOutline(
        points: [CGPoint]?,
        accent: UIColor,
        dimAlpha: CGFloat,
        lineWidth: CGFloat,
        dashed: Bool,
        selected: Bool
    ) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        strokeLayer.strokeColor = accent.cgColor
        strokeLayer.lineWidth = lineWidth
        strokeLayer.shadowColor = accent.cgColor
        strokeLayer.shadowOpacity = selected ? 0.2 : 0.35
        strokeLayer.shadowRadius = selected ? 2 : 6
        strokeLayer.lineDashPattern = dashed ? [8, 6] : nil
        selectionShown = selected
        dimLayer.fillColor = UIColor.black.withAlphaComponent(selected ? 0 : dimAlpha).cgColor
        blurView.alpha = selected ? 1 : 0
        if let points, points.count >= 3 {
            lastPoints = points
            apply(points: points, animated: false)
            updateSubjectLock(centroid: TrackedOutline.centroid(points), holding: selected)
        } else {
            lastPoints = []
            dimLayer.path = nil
            strokeLayer.path = nil
            blurMask.contents = nil
            updateSubjectLock(centroid: nil, holding: false)
        }
        CATransaction.commit()
    }

    /// Plants the food. The picture only shifts inside the zoom crop, so the hold never reveals a black edge.
    func updateSubjectLock(centroid: CGPoint?, holding: Bool) {
        guard holding, let centroid, bounds.width > 1, bounds.height > 1 else {
            holdingFood = false
            plant = nil
            liveCentroid = nil
            targetOffset = .zero
            return
        }
        if plant == nil { plant = centroid }
        liveCentroid = centroid
        holdingFood = true
    }

    func stabilized(_ image: UIImage) -> UIImage {
        let shift = lockOffset
        let z = zoom
        guard z > 1.02 || hypot(shift.x, shift.y) > 1.5 else { return image }
        guard bounds.width > 1, bounds.height > 1, image.size.width > 1, image.size.height > 1 else { return image }
        let fill = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            let drawSize = CGSize(width: image.size.width * z, height: image.size.height * z)
            let origin = CGPoint(
                x: (image.size.width - drawSize.width) / 2 + shift.x / fill,
                y: (image.size.height - drawSize.height) / 2 + shift.y / fill
            )
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    @objc private func stepLock() {
        let dt = CGFloat(min(max(displayLink?.duration ?? (1.0 / 60.0), 1.0 / 120.0), 1.0 / 20.0))
        if holdingFood, let centroid = liveCentroid, var plant = plant, bounds.width > 1 {
            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            let z = lockZoom
            let maxX = bounds.width * 0.5 * (z - 1) * 0.92
            let maxY = bounds.height * 0.5 * (z - 1) * 0.92
            func offset(placing plant: CGPoint) -> CGPoint {
                CGPoint(
                    x: plant.x - center.x - (centroid.x - center.x) * z,
                    y: plant.y - center.y - (centroid.y - center.y) * z
                )
            }
            let pull = 1 - exp(-dt * 2.4)
            let toward = CGPoint(
                x: plant.x + (center.x - plant.x) * pull,
                y: plant.y + (center.y - plant.y) * pull
            )
            let towardOffset = offset(placing: toward)
            if abs(towardOffset.x) <= maxX, abs(towardOffset.y) <= maxY {
                plant = toward
            }
            var desired = offset(placing: plant)
            let leak = 1 - exp(-dt * 1.6)
            if desired.x > maxX {
                plant.x -= (desired.x - maxX) * leak
                desired.x = maxX
            } else if desired.x < -maxX {
                plant.x -= (desired.x + maxX) * leak
                desired.x = -maxX
            }
            if desired.y > maxY {
                plant.y -= (desired.y - maxY) * leak
                desired.y = maxY
            } else if desired.y < -maxY {
                plant.y -= (desired.y + maxY) * leak
                desired.y = -maxY
            }
            self.plant = plant
            targetOffset = desired
        }
        let stiffness: CGFloat = 260
        let damping: CGFloat = 28
        func spring(_ value: CGFloat, velocity: inout CGFloat, target: CGFloat) -> CGFloat {
            let accel = stiffness * (target - value) - damping * velocity
            velocity += accel * dt
            return value + velocity * dt
        }
        lockOffset.x = spring(lockOffset.x, velocity: &lockVelocity.x, target: targetOffset.x)
        lockOffset.y = spring(lockOffset.y, velocity: &lockVelocity.y, target: targetOffset.y)
        zoom = spring(zoom, velocity: &zoomVelocity, target: holdingFood ? lockZoom : 1)
        applyLockTransform()
    }

    private func applyLockTransform() {
        var transform = CATransform3DIdentity
        transform = CATransform3DTranslate(transform, lockOffset.x, lockOffset.y, 0)
        transform = CATransform3DScale(transform, zoom, zoom, 1)
        videoHost.layer.transform = transform
        blurView.layer.transform = transform
        overlayHost.transform = transform
    }

    func flashScanLine() {
        guard lastPoints.count >= 2 else { return }
        let path = UIBezierPath()
        path.move(to: lastPoints[0])
        for point in lastPoints.dropFirst() { path.addLine(to: point) }
        path.close()
        scanLayer.path = path.cgPath
        scanLayer.strokeStart = 0
        scanLayer.strokeEnd = 0
        scanLayer.opacity = 1
        let anim = CABasicAnimation(keyPath: "strokeEnd")
        anim.fromValue = 0
        anim.toValue = 1
        anim.duration = 0.22
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scanLayer.add(anim, forKey: "scan")
        scanLayer.strokeEnd = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self] in
            self?.scanLayer.opacity = 0
        }
    }

    private func apply(points: [CGPoint], animated: Bool) {
        let outline = UIBezierPath()
        outline.move(to: points[0])
        for point in points.dropFirst() { outline.addLine(to: point) }
        outline.close()

        let dim = UIBezierPath(rect: bounds)
        dim.append(outline)
        dim.usesEvenOddFillRule = true
        if selectionShown {
            blurMask.frame = bounds
            blurMask.contents = falloffMask(around: outline)
        }

        if animated {
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.08)
            dimLayer.path = selectionShown ? nil : dim.cgPath
            strokeLayer.path = outline.cgPath
            CATransaction.commit()
        } else {
            dimLayer.path = selectionShown ? nil : dim.cgPath
            strokeLayer.path = outline.cgPath
        }
    }

    /// Clear on the food. Blur strength climbs with distance and stays light even at the edges.
    private func falloffMask(around path: UIBezierPath) -> CGImage? {
        let scale: CGFloat = 0.22
        let width = max(Int(bounds.width * scale), 1)
        let height = max(Int(bounds.height * scale), 1)
        let count = width * height
        let pixels = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        pixels.initialize(repeating: 0, count: count)
        defer { pixels.deallocate() }
        guard let ctx = CGContext(
            data: pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: scale, y: -scale)
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.addPath(path.cgPath)
        ctx.fillPath()

        var dist = [Int](repeating: 1_000_000, count: count)
        for index in 0..<count where pixels[index] > 128 { dist[index] = 0 }
        for y in 0..<height {
            for x in 0..<width {
                let index = y * width + x
                var value = dist[index]
                if x > 0 { value = min(value, dist[index - 1] + 3) }
                if y > 0 {
                    value = min(value, dist[index - width] + 3)
                    if x > 0 { value = min(value, dist[index - width - 1] + 4) }
                    if x + 1 < width { value = min(value, dist[index - width + 1] + 4) }
                }
                dist[index] = value
            }
        }
        for y in stride(from: height - 1, through: 0, by: -1) {
            for x in stride(from: width - 1, through: 0, by: -1) {
                let index = y * width + x
                var value = dist[index]
                if x + 1 < width { value = min(value, dist[index + 1] + 3) }
                if y + 1 < height {
                    value = min(value, dist[index + width] + 3)
                    if x > 0 { value = min(value, dist[index + width - 1] + 4) }
                    if x + 1 < width { value = min(value, dist[index + width + 1] + 4) }
                }
                dist[index] = value
            }
        }

        let clear: CGFloat = 8
        let outer: CGFloat = 320
        let peak: CGFloat = 0.24
        for index in 0..<count {
            let inside = pixels[index] > 128
            let points = CGFloat(dist[index]) / 3 / scale
            let t = min(max((points - clear) / (outer - clear), 0), 1)
            let shaped = t * t * (3 - 2 * t)
            pixels[index] = inside ? 0 : UInt8(shaped * peak * 255)
        }
        guard let provider = CGDataProvider(data: Data(bytes: pixels, count: count) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}

@Observable
private final class FoodCameraSession: NSObject, @unchecked Sendable {
    let captureSession = AVCaptureSession()
    @MainActor var barcode: TrackedBarcode?
    @MainActor var plateStatus: PlateTrackStatus = .searching
    @MainActor var foodHint: String = ""

    @MainActor private weak var previewView: PreviewView?
    /// Used on the metadata / vision queues with the live preview layer.
    nonisolated(unsafe) private weak var previewLayerUnlocked: AVCaptureVideoPreviewLayer?
    nonisolated(unsafe) private var cachedImageOrientation: CGImagePropertyOrientation = .right
    nonisolated(unsafe) private var pinnedPayloadUnlocked: String?
    nonisolated(unsafe) private var lockedFoodInstance: Int = -1

    private let sessionQueue = DispatchQueue(label: "com.filipjarolim.GymBro.food-camera")
    private let visionQueue = DispatchQueue(label: "com.filipjarolim.GymBro.food-vision", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let metadataOutput = AVCaptureMetadataOutput()
    private let stateLock = NSLock()
    private var photoContinuation: CheckedContinuation<Data?, Never>?
    private var barcodeEnabled = true
    private var subjectEnabled = false
    private var isBusy = false
    private var acceptsScans = true
    private var configured = false
    private var videoOutputAttached = false
    private var subjectFrameCounter = 0
    private var cameraPosition: AVCaptureDevice.Position = .back
    private weak var captureDevice: AVCaptureDevice?

    @MainActor private var outlineAccent = UIColor.white
    @MainActor private var outlinePhase: CapturePhase = .live
    @MainActor private var lastOutlinePoints: [CGPoint] = []
    @MainActor private var missFrames = 0
    @MainActor private var clearBarcodeWorkItem: DispatchWorkItem?
    @MainActor private var pinnedPayload: String? {
        didSet { pinnedPayloadUnlocked = pinnedPayload }
    }
    @MainActor private var foodMissFrames = 0
    @MainActor private let quadFilter = QuadMotionFilter()
    /// Vision-normalized silhouette of the last accepted food instance (vision queue + main).
    nonisolated(unsafe) private var lastFoodVisionPoints: [CGPoint] = []
    private struct FoodSight {
        var jpeg: Data
        var labels: [String]
        var at: Date
    }
    private var latestSight: FoodSight?

    func start() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let needsConfigure = !self.configured
            if needsConfigure { self.configured = true }
            self.stateLock.unlock()
            if needsConfigure { self.configure() }
            guard !self.captureSession.isRunning else { return }
            self.captureSession.startRunning()
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            self?.captureSession.stopRunning()
        }
    }

    @MainActor
    func attachPreview(_ view: PreviewView) {
        previewView = view
        previewLayerUnlocked = view.videoPreviewLayer
        pushOutline(points: lastOutlinePoints.isEmpty ? nil : lastOutlinePoints)
    }

    @MainActor
    func applyMode(_ mode: FoodCameraMode) {
        clearBarcodeWorkItem?.cancel()
        clearBarcodeWorkItem = nil
        barcode = nil
        pinnedPayload = nil
        lastOutlinePoints = []
        missFrames = 0
        foodMissFrames = 0
        plateStatus = .searching
        foodHint = ""
        lockedFoodInstance = -1
        lastFoodVisionPoints = []
        clearFoodSight()
        quadFilter.reset()
        pushOutline(points: nil)

        let package = mode == .package
        stateLock.withLock {
            barcodeEnabled = package
            subjectEnabled = !package
        }
        refreshImageOrientation()
        sessionQueue.async { [weak self] in
            self?.setVideoOutputEnabled(!package)
            self?.setFocusRangeNear(package)
        }
    }

    @MainActor
    func pinBarcode(payload: String) {
        pinnedPayload = payload
    }

    @MainActor
    func setOutlineStyle(phase: CapturePhase, accent: UIColor) {
        outlinePhase = phase
        outlineAccent = accent
        pushOutline(points: lastOutlinePoints.isEmpty ? nil : lastOutlinePoints)
    }

    @MainActor
    func stabilizedPhoto(_ image: UIImage) -> UIImage {
        previewView?.stabilized(image) ?? image
    }

    @MainActor
    func flashScanLine() {
        previewView?.flashScanLine()
    }

    @MainActor
    func refreshImageOrientation() {
        cachedImageOrientation = VisionPreviewMapper.imageOrientation(
            for: VisionPreviewMapper.interfaceOrientation(),
            camera: cameraPosition
        )
    }

    @MainActor
    func allowAnotherScan() {
        clearBarcodeWorkItem?.cancel()
        clearBarcodeWorkItem = nil
        stateLock.withLock { acceptsScans = true }
        barcode = nil
        pinnedPayload = nil
        lastOutlinePoints = []
        missFrames = 0
        foodMissFrames = 0
        plateStatus = .searching
        foodHint = ""
        lockedFoodInstance = -1
        lastFoodVisionPoints = []
        clearFoodSight()
        quadFilter.reset()
        pushOutline(points: nil)
    }

    @MainActor
    func pauseScans() {
        stateLock.withLock { acceptsScans = false }
    }

    func captureJPEG() async -> Data? {
        await withCheckedContinuation { continuation in
            sessionQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(returning: nil)
                    return
                }
                self.stateLock.lock()
                self.photoContinuation = continuation
                self.stateLock.unlock()
                let settings = AVCapturePhotoSettings()
                self.photoOutput.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    private func configure() {
        captureSession.beginConfiguration()
        if captureSession.canSetSessionPreset(.hd1920x1080) {
            captureSession.sessionPreset = .hd1920x1080
        } else if captureSession.canSetSessionPreset(.high) {
            captureSession.sessionPreset = .high
        }

        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device),
            captureSession.canAddInput(input)
        else {
            captureSession.commitConfiguration()
            return
        }
        cameraPosition = device.position
        captureDevice = device
        captureSession.addInput(input)
        configureDevice(device, nearFocus: true)

        if captureSession.canAddOutput(photoOutput) {
            captureSession.addOutput(photoOutput)
        }

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        ]

        if captureSession.canAddOutput(metadataOutput) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            let supported = metadataOutput.availableMetadataObjectTypes
            let wanted: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .code128, .code39, .qr]
            metadataOutput.metadataObjectTypes = wanted.filter(supported.contains)
        }

        captureSession.commitConfiguration()
    }

    private func configureDevice(_ device: AVCaptureDevice, nearFocus: Bool) {
        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isSmoothAutoFocusSupported {
                device.isSmoothAutoFocusEnabled = true
            }
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }
            if device.isLowLightBoostSupported {
                device.automaticallyEnablesLowLightBoostWhenAvailable = true
            }
            if device.isAutoFocusRangeRestrictionSupported {
                device.autoFocusRangeRestriction = nearFocus ? .near : .none
            }
            device.unlockForConfiguration()
        } catch {}
    }

    private func setFocusRangeNear(_ near: Bool) {
        guard let device = captureDevice else { return }
        configureDevice(device, nearFocus: near)
    }

    private func setVideoOutputEnabled(_ enabled: Bool) {
        captureSession.beginConfiguration()
        if enabled {
            if !videoOutputAttached, captureSession.canAddOutput(videoOutput) {
                captureSession.addOutput(videoOutput)
                videoOutput.setSampleBufferDelegate(self, queue: visionQueue)
                videoOutputAttached = true
            }
        } else if videoOutputAttached {
            captureSession.removeOutput(videoOutput)
            videoOutputAttached = false
        }
        captureSession.commitConfiguration()
    }

    private func detectSubject(in buffer: CVPixelBuffer, classifyPass: Bool) {
        let orientation = cachedImageOrientation
        guard let previewLayer = previewLayerUnlocked else { return }
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: orientation, options: [:])

        guard let picked = selectFood(in: buffer, orientation: orientation, using: handler, classify: classifyPass) else {
            DispatchQueue.main.async { [weak self] in
                self?.noteFoodMiss()
            }
            return
        }

        lockedFoodInstance = picked.instance
        let label = picked.label
        let layer = picked.points.map { point in
            if picked.oriented {
                return VisionPreviewMapper.layerPoint(
                    fromVision: point,
                    orientation: orientation,
                    previewLayer: previewLayer
                )
            }
            let device = CGPoint(x: point.x, y: 1 - point.y)
            return previewLayer.layerPointConverted(fromCaptureDevicePoint: device)
        }
        DispatchQueue.main.async { [weak self] in
            self?.publishSubject(layerPoints: layer, visionPoints: picked.points, foodScore: 1.8, label: label)
        }
    }

    /// The instance index is not stable across frames, so a locked number was outlining a different blob every time.
    /// Follow the mask boundary, and only keep a region the image classifier calls food.
    private func selectFood(
        in buffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        using handler: VNImageRequestHandler,
        classify: Bool
    ) -> (instance: Int, points: [CGPoint], oriented: Bool, label: String)? {
        guard let mask = foregroundMask(using: handler) else { return nil }
        let oriented = FoodMaskOutline.matchesOrientedImage(mask.instanceMask, buffer: buffer, orientation: orientation)
        let previous = lastFoodVisionPoints
        var candidates: [(instance: Int, blob: FoodMaskOutline.Blob, overlap: Float)] = []
        for instance in mask.allInstances {
            guard let blob = FoodMaskOutline.outline(instance: instance, in: mask.instanceMask) else { continue }
            guard blob.fraction > 0.035, blob.fraction < 0.68 else { continue }
            if FoodMaskOutline.touchesMostEdges(blob.bounds) { continue }
            let overlap: Float
            if previous.isEmpty {
                overlap = 0
            } else {
                overlap = Float(OutlineMath.iou(
                    blob.points.map { CGPoint(x: $0.x * 1000, y: $0.y * 1000) },
                    previous.map { CGPoint(x: $0.x * 1000, y: $0.y * 1000) }
                ))
            }
            candidates.append((instance, blob, overlap))
        }
        candidates.sort { $0.blob.fraction > $1.blob.fraction }

        var ranked: [(instance: Int, points: [CGPoint], score: Float, labels: [String], roi: CGRect)] = []
        if !classify {
            for candidate in candidates where candidate.overlap > 0.28 {
                ranked.append((candidate.instance, candidate.blob.points, candidate.overlap, [], candidate.blob.bounds))
            }
        } else {
            for candidate in candidates.prefix(4) {
                guard let judged = FoodVisionClassifier.judge(
                    buffer: buffer,
                    orientation: orientation,
                    visionROI: candidate.blob.bounds
                ) else { continue }
                let stillThere = candidate.overlap > 0.42 && judged.holds
                guard judged.isFood || stillThere else { continue }
                let center = TrackedOutline.centroid(candidate.blob.points.map { CGPoint(x: $0.x, y: 1 - $0.y) })
                let fromCenter = hypot(center.x - 0.5, center.y - 0.5)
                let score = judged.score + candidate.overlap * 0.45 - Float(fromCenter) * 0.3
                ranked.append((candidate.instance, candidate.blob.points, score, judged.labels, candidate.blob.bounds))
            }
        }
        ranked.sort { $0.score > $1.score }
        guard let best = ranked.first else { return nil }
        if classify {
            let jpeg = FoodVisionClassifier.jpeg(of: buffer, orientation: orientation, visionROI: best.roi)
            storeFoodSight(jpeg: jpeg, labels: best.labels)
        }
        let smoothed = OutlineMath.chaikin(TrackedOutline.resample(best.points, count: 24), iterations: 1)
        let ring = FoodMaskOutline.stabilize(TrackedOutline.resample(smoothed, count: 24))
        return (best.instance, ring, oriented, best.labels.first ?? "")
    }

    private func foregroundMask(using handler: VNImageRequestHandler) -> VNInstanceMaskObservation? {
        let maskRequest = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([maskRequest])) != nil else { return nil }
        return maskRequest.results?.first
    }

    @MainActor
    private func publishBarcode(payload: String, layerCorners: [CGPoint]) {
        guard payload.filter(\.isNumber).count >= 8 || payload.count >= 8 else { return }
        guard layerCorners.count >= 4 else { return }

        // Once pinned, ignore other codes so the outline never jumps sideways.
        if let pinned = pinnedPayload, pinned != payload {
            return
        }

        clearBarcodeWorkItem?.cancel()
        clearBarcodeWorkItem = nil
        missFrames = 0

        let raw = Array(layerCorners.prefix(4))
        var corners = TrackedOutline.alignQuad(previous: lastOutlinePoints, next: raw)
        if !OutlineMath.isConvexQuad(corners) {
            // Fall back to ordered clockwise if raw corners crossed.
            corners = TrackedOutline.orderedClockwise(raw)
            guard OutlineMath.isConvexQuad(corners) else { return }
        }

        let pinned = pinnedPayload == payload
            || outlinePhase == .framed
            || outlinePhase == .locking
            || outlinePhase == .scanning

        // Constant-velocity + One-Euro α + parallelogram relax → sticks under camera motion.
        let filtered = quadFilter.observe(corners, now: CACurrentMediaTime(), locked: pinned)
        lastOutlinePoints = filtered
        barcode = TrackedBarcode(
            payload: payload,
            outline: TrackedOutline(id: payload, layerPoints: filtered)
        )
        pushOutline(points: filtered)
    }

    @MainActor
    private func publishSubject(layerPoints: [CGPoint], visionPoints: [CGPoint], foodScore: Float, label: String) {
        guard subjectEnabledUnlocked() else { return }
        let acquired = plateStatus != .locked
        foodMissFrames = 0
        plateStatus = .locked
        let cleaned = label
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let staple = FoodStaples.match(cleaned) {
            foodHint = staple.name.prefix(1).uppercased() + staple.name.dropFirst()
        } else if !cleaned.isEmpty {
            foodHint = cleaned.prefix(1).uppercased() + cleaned.dropFirst()
        }
        if acquired {
            GymBroHaptics.selection()
        }
        lastFoodVisionPoints = visionPoints
        let previous = lastOutlinePoints
        // Speed-aware One-Euro blend so silhouette tracks camera without jitter.
        let dt = 1.0 / 30.0
        let speed = OutlineMath.meanSpeed(from: previous, to: layerPoints, dt: dt)
        let jump = previous.isEmpty
            ? 0
            : hypot(
                TrackedOutline.centroid(previous).x - TrackedOutline.centroid(layerPoints).x,
                TrackedOutline.centroid(previous).y - TrackedOutline.centroid(layerPoints).y
            )
        let alpha = previous.isEmpty || jump > 140
            ? 0.72
            : OutlineMath.adaptiveAlpha(speed: speed, dt: dt, fMin: 0.8, beta: 0.012)
        let smoothed = TrackedOutline.smoothed(
            from: previous.isEmpty ? nil : previous,
            to: layerPoints,
            amount: min(alpha, 0.42)
        )
        lastOutlinePoints = smoothed
        pushOutline(points: smoothed)
    }

    @MainActor
    private func noteFoodMiss() {
        foodMissFrames += 1
        // Hold last food outline briefly while re-acquiring.
        guard foodMissFrames >= 8 else { return }
        plateStatus = .searching
        foodHint = ""
        lockedFoodInstance = -1
        lastFoodVisionPoints = []
        lastOutlinePoints = []
        clearFoodSight()
        pushOutline(points: nil)
    }

    func latestFoodSight() -> (jpeg: Data, labels: [String])? {
        stateLock.lock()
        let sight = latestSight
        stateLock.unlock()
        guard let sight, Date().timeIntervalSince(sight.at) < 2.5 else { return nil }
        return (sight.jpeg, sight.labels)
    }

    private func storeFoodSight(jpeg: Data?, labels: [String]) {
        guard let jpeg, jpeg.count > 800 else { return }
        let sight = FoodSight(jpeg: jpeg, labels: labels, at: .now)
        stateLock.lock()
        latestSight = sight
        stateLock.unlock()
    }

    private func clearFoodSight() {
        stateLock.lock()
        latestSight = nil
        stateLock.unlock()
    }

    @MainActor
    private func scheduleBarcodeClear() {
        let pinned = pinnedPayload != nil
            || outlinePhase == .locking
            || outlinePhase == .scanning
            || outlinePhase == .framed
        missFrames += 1

        // Coast along estimated velocity so the outline keeps riding the code during brief misses.
        if pinned || missFrames <= 8, let coast = quadFilter.predict(now: CACurrentMediaTime()) {
            lastOutlinePoints = coast
            if let payload = pinnedPayload ?? barcode?.payload {
                barcode = TrackedBarcode(
                    payload: payload,
                    outline: TrackedOutline(id: payload, layerPoints: coast)
                )
            }
            pushOutline(points: coast)
        }

        let threshold = pinned ? 18 : 4
        guard missFrames >= threshold else { return }
        clearBarcodeWorkItem?.cancel()
        let delay: TimeInterval = pinned ? 0.55 : 0.14
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.pinnedPayload != nil {
                // Keep last predicted pose; do not erase while still locking.
                return
            }
            self.barcode = nil
            self.lastOutlinePoints = []
            self.quadFilter.reset()
            self.pushOutline(points: nil)
        }
        clearBarcodeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    @MainActor
    private func pushOutline(points: [CGPoint]?) {
        let foodLocked = plateStatus == .locked && points != nil
        let style = outlineVisuals(for: outlinePhase)
        previewView?.setOutline(
            points: points,
            accent: outlineAccent.withAlphaComponent(foodLocked ? 1 : style.alpha),
            dimAlpha: foodLocked ? 0 : style.dim,
            lineWidth: foodLocked ? 3.5 : style.width,
            dashed: foodLocked ? false : style.dashed,
            selected: foodLocked
        )
    }

    private func outlineVisuals(for phase: CapturePhase) -> (dim: CGFloat, width: CGFloat, dashed: Bool, alpha: CGFloat) {
        switch phase {
        case .live: return (0.12, 2.2, true, 0.85)
        case .framed: return (0.28, 2.6, false, 1)
        case .locking: return (0.38, 3.0, false, 1)
        case .scanning: return (0.55, 3.4, false, 1)
        case .transitioning: return (0.65, 2.5, false, 0.7)
        }
    }

    private func subjectEnabledUnlocked() -> Bool {
        stateLock.withLock { subjectEnabled }
    }
}

/// The foreground mask is the shape. Contours of the color photo were tracing texture, not the food.
private enum FoodMaskOutline {
    struct Blob {
        var points: [CGPoint]
        var fraction: CGFloat
        var bounds: CGRect
    }

    static func matchesOrientedImage(
        _ mask: CVPixelBuffer,
        buffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> Bool {
        let maskPortrait = CVPixelBufferGetHeight(mask) >= CVPixelBufferGetWidth(mask)
        let bufferPortrait = CVPixelBufferGetHeight(buffer) >= CVPixelBufferGetWidth(buffer)
        let swaps: Bool
        switch orientation {
        case .left, .leftMirrored, .right, .rightMirrored:
            swaps = true
        default:
            swaps = false
        }
        let analysisPortrait = swaps ? !bufferPortrait : bufferPortrait
        return maskPortrait == analysisPortrait
    }

    static func touchesMostEdges(_ bounds: CGRect) -> Bool {
        var hits = 0
        if bounds.minX < 0.02 { hits += 1 }
        if bounds.minY < 0.02 { hits += 1 }
        if bounds.maxX > 0.98 { hits += 1 }
        if bounds.maxY > 0.98 { hits += 1 }
        return hits >= 3
    }

    static func outline(instance: Int, in mask: CVPixelBuffer) -> Blob? {
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        let width = CVPixelBufferGetWidth(mask)
        let height = CVPixelBufferGetHeight(mask)
        guard width > 8, height > 8, let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(mask)
        let bytesPerPixel = max(bytesPerRow / max(width, 1), 1)
        guard bytesPerPixel == 1 || bytesPerPixel == 2 || bytesPerPixel == 4 else { return nil }

        func value(_ x: Int, _ y: Int) -> Int {
            let row = base.advanced(by: y * bytesPerRow)
            switch bytesPerPixel {
            case 4:
                return Int(row.advanced(by: x * 4).assumingMemoryBound(to: Float.self).pointee.rounded())
            case 2:
                return Int(row.advanced(by: x * 2).assumingMemoryBound(to: UInt16.self).pointee)
            default:
                return Int(row.assumingMemoryBound(to: UInt8.self)[x])
            }
        }

        var count = 0
        var minX = width
        var minY = height
        var maxX = 0
        var maxY = 0
        for y in 0 ..< height {
            for x in 0 ..< width where value(x, y) == instance {
                count += 1
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard count > 40, maxX >= minX, maxY >= minY else { return nil }
        let fraction = CGFloat(count) / CGFloat(width * height)
        let nx8 = [0, 1, 1, 1, 0, -1, -1, -1]
        let ny8 = [-1, -1, 0, 1, 1, 1, 0, -1]
        func on(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < width, y < height else { return false }
            return value(x, y) == instance
        }
        var sx = minX
        while sx <= maxX, !on(sx, minY) { sx += 1 }
        guard on(sx, minY) else { return nil }
        var closed = false
        var walked: [(Int, Int)] = [(sx, minY)]
        var cx = sx
        var cy = minY
        var back = 0
        let limit = max((maxX - minX + maxY - minY) * 8, 32)
        for _ in 0 ..< limit {
            var stepped = false
            let begin = (back + 1) % 8
            for offset in 0 ..< 8 {
                let dir = (begin + offset) % 8
                let nextX = cx + nx8[dir]
                let nextY = cy + ny8[dir]
                if on(nextX, nextY) {
                    back = (dir + 4) % 8
                    cx = nextX
                    cy = nextY
                    stepped = true
                    break
                }
            }
            if !stepped { break }
            if cx == sx, cy == minY, walked.count > 2 {
                closed = true
                break
            }
            walked.append((cx, cy))
        }
        guard closed, walked.count >= 8 else { return nil }
        let vision = walked.map { point in
            CGPoint(
                x: (CGFloat(point.0) + 0.5) / CGFloat(width),
                y: 1 - (CGFloat(point.1) + 0.5) / CGFloat(height)
            )
        }
        return Blob(points: vision, fraction: fraction, bounds: TrackedOutline.bounds(vision))
    }

    /// Same start point and winding every frame, so the live ring does not twist into a scribble.
    static func stabilize(_ points: [CGPoint]) -> [CGPoint] {
        guard points.count >= 3 else { return points }
        var ring = points
        if OutlineMath.polygonArea(ring) < 0 {
            ring.reverse()
        }
        var best = 0
        for index in ring.indices {
            let point = ring[index]
            let current = ring[best]
            if point.y > current.y + 0.004 || (abs(point.y - current.y) <= 0.004 && point.x < current.x) {
                best = index
            }
        }
        guard best > 0 else { return ring }
        return Array(ring[best...]) + Array(ring[..<best])
    }
}

/// Scores Vision image-classification labels for “is this edible food?”
private enum FoodVisionClassifier {
    static let minimumScore: Float = 0.45
    /// Composite S = 1.15·classify + 0.85·Q + 0.55·aspect + 0.70·center + 0.50·size (+ temporal)
    static let minimumComposite: Float = 1.35

    private static let positive: [String] = [
        "food", "pizza", "pasta", "salad", "soup", "bread",
        "fruit", "vegetable", "meat", "dessert", "sandwich", "burger", "hamburger", "rice",
        "noodle", "cake", "cheese", "egg", "fish", "chicken", "steak", "sushi", "taco",
        "coffee", "juice", "yogurt",
        "cereal", "pancake", "waffle", "bagel", "donut", "cookie", "ice cream", "chocolate",
        "apple", "banana", "orange", "tomato", "potato", "french fries", "fries", "hot dog", "hotdog", "burrito",
        "ramen", "curry", "stew", "porridge", "oatmeal", "dumpling", "pastry", "croissant",
        "muffin", "pie", "entree", "bbq", "seafood", "shrimp",
        "noodles", "toast", "omelet", "omelette", "smoothie", "milkshake",
        "guacamole", "hummus", "falafel", "kebab", "shawarma", "bao",
        "lasagna", "risotto", "paella", "chowder", "chili", "wings", "ribs", "bacon", "sausage",
        "pretzel", "cracker", "nacho", "quesadilla", "enchilada", "tamale",
        "poke", "acai", "granola", "trail mix", "berry", "grape", "melon", "avocado",
        "broccoli", "carrot", "corn", "lentil", "tofu", "tempeh", "seitan",
    ]

    private static let negative: [String] = [
        "person", "man", "woman", "boy", "girl", "face", "human", "hand", "finger", "thumb",
        "arm", "palm", "phone", "smartphone", "cellular telephone", "laptop", "computer",
        "keyboard", "remote", "television", "monitor", "screen", "furniture", "sofa", "couch",
        "chair", "wall", "floor", "ceiling", "building", "car", "vehicle", "book", "paper",
        "cardboard", "envelope", "newspaper", "magazine", "plastic bag", "shopping bag",
        "backpack", "handbag", "wallet", "key", "tool", "scissors", "pen", "pencil",
        "nail", "skin", "beard", "hair", "clothing", "jersey", "shoe", "sock",
    ]

    private static let images = CIContext()

    static func judge(
        buffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        visionROI: CGRect
    ) -> (score: Float, labels: [String], isFood: Bool, holds: Bool)? {
        let roi = padded(visionROI)
        guard roi.width > 0.04, roi.height > 0.04 else { return nil }
        let request = VNClassifyImageRequest()
        request.regionOfInterest = roi
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: orientation, options: [:])
        guard (try? handler.perform([request])) != nil else { return nil }
        let observations = (request.results as? [VNClassificationObservation]) ?? []
        return assess(observations)
    }

    static func jpeg(of buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation, visionROI: CGRect) -> Data? {
        let roi = padded(visionROI)
        guard roi.width > 0.04, roi.height > 0.04 else { return nil }
        let image = CIImage(cvPixelBuffer: buffer).oriented(orientation)
        let extent = image.extent
        guard extent.width > 1, extent.height > 1 else { return nil }
        let rect = CGRect(
            x: extent.minX + roi.minX * extent.width,
            y: extent.minY + roi.minY * extent.height,
            width: roi.width * extent.width,
            height: roi.height * extent.height
        ).integral
        let cropped = image.cropped(to: rect)
        guard let cg = images.createCGImage(cropped, from: cropped.extent) else { return nil }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.82)
    }

    private static func padded(_ roi: CGRect) -> CGRect {
        var box = roi.insetBy(dx: -roi.width * 0.08, dy: -roi.height * 0.08)
        box.origin.x = min(max(box.origin.x, 0), 0.96)
        box.origin.y = min(max(box.origin.y, 0), 0.96)
        box.size.width = min(max(box.width, 0), 1 - box.origin.x)
        box.size.height = min(max(box.height, 0), 1 - box.origin.y)
        return box
    }

    private static func matches(_ id: String, _ term: String) -> Bool {
        if term.count >= 5 { return id.contains(term) }
        let words = id.split(separator: " ").map(String.init)
        return words.contains(term)
    }

    private static func assess(_ observations: [VNClassificationObservation]) -> (score: Float, labels: [String], isFood: Bool, holds: Bool) {
        var food: Float = 0
        var blocked: Float = 0
        var labels: [String] = []
        for obs in observations.prefix(10) {
            let id = obs.identifier.lowercased()
            if negative.contains(where: { matches(id, $0) }) {
                blocked += obs.confidence
                continue
            }
            if positive.contains(where: { matches(id, $0) }) {
                food += obs.confidence
                if obs.confidence >= 0.06, labels.count < 3 {
                    labels.append(obs.identifier)
                }
            }
        }
        let holds = food >= 0.08 && food >= blocked
        let isFood = food >= 0.12 && food >= blocked + 0.04 && !labels.isEmpty
        return (food, labels, isFood, holds)
    }

    static func read(pixelBuffer: CVPixelBuffer) -> (score: Float, labels: [String]) {
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        guard (try? handler.perform([request])) != nil else { return (0, []) }
        let observations = (request.results as? [VNClassificationObservation]) ?? []
        let judged = assess(observations)
        return (judged.score, judged.labels)
    }

    static func jpeg(from buffer: CVPixelBuffer) -> Data? {
        let image = CIImage(cvPixelBuffer: buffer)
        guard let cg = images.createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.82)
    }
}

extension FoodCameraSession: AVCaptureMetadataOutputObjectsDelegate {
    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        // Delegate runs on the main queue. Transform here (needs live AV objects),
        // then publish Sendable corners without capturing metadataObjects across isolation.
        stateLock.lock()
        let enabled = barcodeEnabled && acceptsScans
        stateLock.unlock()
        guard enabled else { return }
        guard let previewLayer = previewLayerUnlocked else { return }

        let pinned = pinnedPayloadUnlocked
        var payload: String?
        var corners: [CGPoint]?
        var pinnedHit: (String, [CGPoint])?
        var firstHit: (String, [CGPoint])?
        for object in metadataObjects {
            guard let code = object as? AVMetadataMachineReadableCodeObject,
                  let value = code.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty,
                  let transformed = previewLayer.transformedMetadataObject(for: code) as? AVMetadataMachineReadableCodeObject,
                  transformed.corners.count >= 4
            else { continue }
            if firstHit == nil { firstHit = (value, transformed.corners) }
            if let pinned, value == pinned {
                pinnedHit = (value, transformed.corners)
                break
            }
        }
        if let pinnedHit {
            payload = pinnedHit.0
            corners = pinnedHit.1
        } else if pinned == nil, let firstHit {
            payload = firstHit.0
            corners = firstHit.1
        } else {
            // Pinned code briefly lost — keep ghost outline; do not jump to another code.
            payload = nil
            corners = nil
        }

        let foundPayload = payload
        let foundCorners = corners
        MainActor.assumeIsolated {
            if let foundPayload, let foundCorners {
                publishBarcode(payload: foundPayload, layerCorners: foundCorners)
            } else {
                scheduleBarcodeClear()
            }
        }
    }
}

extension FoodCameraSession: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        stateLock.lock()
        if isBusy || !subjectEnabled {
            stateLock.unlock()
            return
        }
        isBusy = true
        subjectFrameCounter += 1
        let sample = subjectFrameCounter % 2 == 0
        stateLock.unlock()
        defer {
            stateLock.lock()
            isBusy = false
            stateLock.unlock()
        }
        guard sample else { return }
        detectSubject(in: buffer, classifyPass: true)
    }
}

extension FoodCameraSession: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        stateLock.lock()
        let continuation = photoContinuation
        photoContinuation = nil
        stateLock.unlock()
        continuation?.resume(returning: data)
    }
}
