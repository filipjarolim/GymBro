import Combine
import RealityKit
import SwiftUI
import UIKit

/// One attachment, composited on the page. The viewport draws no backdrop,
/// floor, or contact shadow, so page washes and chrome shadows continue through it.
/// Drag to orbit. Pinch to zoom. A bundled USDZ replaces the stand-in.
struct Stage3DView: UIViewRepresentable {
    var model: StageModel

    func makeCoordinator() -> StageViewport {
        StageViewport()
    }

    func makeUIView(context: Context) -> ClearStageView {
        let view = ClearStageView(frame: .zero)
        context.coordinator.start(on: view)
        return view
    }

    func updateUIView(_ view: ClearStageView, context: Context) {
        context.coordinator.show(model)
    }
}

/// Non-AR RealityKit view whose framebuffer keeps alpha, so only the model is drawn.
final class ClearStageView: ARView {
    required init(frame: CGRect) {
        super.init(frame: frame, cameraMode: .nonAR, automaticallyConfigureSession: false)
        clearBackdrop()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// RealityKit writes an opaque color back onto the view. Keep the framebuffer clear.
    override var backgroundColor: UIColor? {
        get { UIColor.clear }
        set { super.backgroundColor = UIColor.clear }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        clearBackdrop()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        isOpaque = false
        backgroundColor = UIColor.clear
        environment.background = .color(UIColor.clear)
        if let metal = layer as? CAMetalLayer {
            metal.isOpaque = false
            metal.backgroundColor = UIColor.clear.cgColor
        }
        superview?.isOpaque = false
        superview?.backgroundColor = UIColor.clear
    }

    private func clearBackdrop() {
        isOpaque = false
        backgroundColor = UIColor.clear
        environment.background = .color(UIColor.clear)
        renderOptions = [
            .disableGroundingShadows,
            .disableMotionBlur,
            .disableDepthOfField,
            .disableHDR,
            .disableAutomaticLighting,
            .disableAREnvironmentLighting,
        ]
    }
}

@MainActor
final class StageViewport: NSObject {
    private weak var view: ClearStageView?
    private let camera = PerspectiveCamera()
    private let cameraAnchor = AnchorEntity(world: .zero)
    private let contentAnchor = AnchorEntity(world: .zero)
    private var probe: Entity?
    private var shown: StageModel?
    private var generation = 0
    private var yaw: Float = 0.6
    private var pitch: Float = 0.32
    private var distance: Float = 1.45
    private var lookAt: SIMD3<Float> = [0, 0.12, 0]
    private var subscription: (any Cancellable)?

    func start(on view: ClearStageView) {
        self.view = view
        camera.camera.fieldOfViewInDegrees = 32
        cameraAnchor.addChild(camera)
        view.scene.addAnchor(cameraAnchor)

        let lights = AnchorEntity(world: .zero)
        probe = StageScene.addLights(to: lights)
        view.scene.addAnchor(lights)
        view.scene.addAnchor(contentAnchor)
        placeCamera()

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)

        subscription = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in
            guard let self else { return }
            StageScene.sustainSpin(in: self.contentAnchor)
        }
    }

    func show(_ model: StageModel) {
        guard shown != model else { return }
        shown = model
        generation += 1
        let token = generation
        contentAnchor.children.removeAll()
        let probe = probe
        Task { @MainActor in
            let subject = await StageScene.subject(for: model, environment: probe)
            guard token == self.generation else { return }
            self.contentAnchor.addChild(StageScene.physicsFloor())
            self.contentAnchor.addChild(subject)
            let bounds = subject.visualBounds(relativeTo: self.contentAnchor)
            self.lookAt = bounds.center
            self.placeCamera()
        }
    }

    private func placeCamera() {
        let horizontal = distance * cos(pitch)
        let eye = lookAt + SIMD3<Float>(
            horizontal * sin(yaw),
            distance * sin(pitch),
            horizontal * cos(yaw)
        )
        camera.look(at: lookAt, from: eye, relativeTo: nil)
    }

    @objc nonisolated func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: gesture.view)
        gesture.setTranslation(.zero, in: gesture.view)
        let dx = Float(translation.x)
        let dy = Float(translation.y)
        Task { @MainActor in
            self.yaw += dx * 0.006
            self.pitch = min(1.05, max(-0.2, self.pitch - dy * 0.006))
            self.placeCamera()
        }
    }

    @objc nonisolated func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        let scale = Float(gesture.scale)
        gesture.scale = 1
        guard scale > 0 else { return }
        Task { @MainActor in
            self.distance = min(2.6, max(0.7, self.distance / scale))
            self.placeCamera()
        }
    }
}

@MainActor
enum StageScene {
    /// Longest side of a framed subject, in the stage's units.
    static let displaySpan: Float = 0.7
    private static let subjectName = "subject"

    /// Reflections only. Not drawn behind the model.
    static func studio() -> EnvironmentResource? {
        try? EnvironmentResource(equirectangular: studioMap())
    }

    /// Directional lights shape the metal. Nothing here receives light except the model.
    static func addLights(to parent: Entity) -> Entity? {
        let key = DirectionalLight()
        key.light.intensity = 8000
        key.light.color = UIColor(red: 1, green: 0.98, blue: 0.94, alpha: 1)
        key.look(at: .zero, from: [0.55, 1.15, 0.7], relativeTo: nil)
        parent.addChild(key)

        let fill = DirectionalLight()
        fill.light.intensity = 1800
        fill.light.color = UIColor(red: 0.78, green: 0.84, blue: 0.95, alpha: 1)
        fill.look(at: .zero, from: [-0.85, 0.35, 0.4], relativeTo: nil)
        parent.addChild(fill)

        let rim = DirectionalLight()
        rim.light.intensity = 2800
        rim.light.color = UIColor(white: 0.95, alpha: 1)
        rim.look(at: .zero, from: [-0.2, 0.7, -1.1], relativeTo: nil)
        parent.addChild(rim)

        guard let environment = studio() else { return nil }
        let probe = Entity()
        probe.name = "studio-light"
        probe.components.set(ImageBasedLightComponent(source: .single(environment), intensityExponent: 0.35))
        parent.addChild(probe)
        return probe
    }

    static func subject(for model: StageModel, environment: Entity?) async -> Entity {
        let host = Entity()
        host.name = subjectName
        if let url = model.bundledURL, let loaded = try? await Entity(contentsOf: url) {
            host.addChild(loaded)
        } else {
            for part in model.parts {
                host.addChild(entity(for: part))
            }
        }
        polish(host)
        frame(host)
        sitOnFloor(host)
        host.position.y += 0.03
        if let environment {
            receiveStudioLight(host, from: environment)
        }
        let bounds = host.visualBounds(relativeTo: host)
        let shape = ShapeResource.generateBox(size: bounds.extents)
        host.components.set(CollisionComponent(shapes: [shape]))
        var body = PhysicsBodyComponent(
            massProperties: .init(mass: 1.2),
            material: .generate(staticFriction: 0.7, dynamicFriction: 0.45, restitution: 0.04),
            mode: .dynamic
        )
        body.isRotationLocked = (x: true, y: false, z: true)
        body.isTranslationLocked = (x: true, y: false, z: true)
        host.components.set(body)
        host.components.set(PhysicsMotionComponent(linearVelocity: .zero, angularVelocity: [0, 0.55, 0]))
        return host
    }

    /// Keeps the slow turn. Friction would otherwise stop it.
    static func sustainSpin(in anchor: Entity) {
        guard let subject = anchor.findEntity(named: subjectName),
              var motion = subject.components[PhysicsMotionComponent.self] else { return }
        motion.angularVelocity = [0, 0.55, 0]
        motion.linearVelocity.x = 0
        motion.linearVelocity.z = 0
        subject.components.set(motion)
    }

    /// Collision only. A visible floor catches the key light and draws the viewport edge.
    static func physicsFloor() -> Entity {
        let floor = Entity()
        let shape = ShapeResource.generateBox(width: 4, height: 0.02, depth: 4)
        floor.components.set(CollisionComponent(shapes: [shape]))
        floor.components.set(PhysicsBodyComponent(massProperties: .init(mass: 0), mode: .static))
        floor.position.y = -0.01
        return floor
    }

    private static func polish(_ entity: Entity) {
        if var model = entity.components[ModelComponent.self] {
            model.materials = model.materials.map { finish($0) }
            entity.components.set(model)
        }
        for child in entity.children {
            polish(child)
        }
    }

    private static func finish(_ material: any RealityKit.Material) -> any RealityKit.Material {
        guard var surface = material as? PhysicallyBasedMaterial else { return material }
        if surface.metallic.scale > 0.4 {
            surface.clearcoat.scale = 0.8
            surface.clearcoatRoughness.scale = 0.16
        } else {
            surface.roughness.scale = max(surface.roughness.scale, 0.55)
        }
        return surface
    }

    private static func receiveStudioLight(_ entity: Entity, from probe: Entity) {
        if entity.components[ModelComponent.self] != nil {
            entity.components.set(ImageBasedLightReceiverComponent(imageBasedLight: probe))
        }
        for child in entity.children {
            receiveStudioLight(child, from: probe)
        }
    }

    private static func studioMap() -> CGImage {
        let width = 768
        let height = 384
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            let colors = [
                UIColor(white: 0.86, alpha: 1).cgColor,
                UIColor(red: 0.62, green: 0.64, blue: 0.68, alpha: 1).cgColor,
                UIColor(white: 0.18, alpha: 1).cgColor,
            ] as CFArray
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 0.46, 1]
            )!
            context.cgContext.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: 0, y: height),
                options: []
            )
            func blob(_ center: CGPoint, radius: CGFloat, white: CGFloat) {
                context.cgContext.setFillColor(UIColor(white: white, alpha: 0.85).cgColor)
                context.cgContext.fillEllipse(in: CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }
            blob(CGPoint(x: 170, y: 78), radius: 96, white: 1)
            blob(CGPoint(x: 560, y: 120), radius: 64, white: 0.92)
        }
        return image.cgImage!
    }

    private static func entity(for part: StagePart) -> ModelEntity {
        let mesh: MeshResource
        switch part.shape {
        case .box:
            let corner = min(part.width, part.height, max(part.depth, 0.001)) * 0.18
            mesh = .generateBox(
                width: part.width,
                height: part.height,
                depth: max(part.depth, 0.001),
                cornerRadius: min(corner, min(part.width, part.height, max(part.depth, 0.001)) * 0.49)
            )
        case .sphere:
            mesh = .generateSphere(radius: part.width)
        case .cylinder:
            mesh = .generateCylinder(height: max(part.height, 0.001), radius: part.width)
        }
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: UIColor(
            red: CGFloat(part.color.r),
            green: CGFloat(part.color.g),
            blue: CGFloat(part.color.b),
            alpha: 1
        ))
        material.roughness = .init(scale: part.roughness)
        material.metallic = .init(scale: part.metal)
        if part.metal > 0.4 {
            material.clearcoat = .init(scale: 0.8)
            material.clearcoatRoughness = .init(scale: 0.16)
        }
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position = [part.x, part.y, part.z]
        if part.roll != 0 {
            entity.orientation = simd_quatf(angle: part.roll, axis: [0, 0, 1])
        }
        return entity
    }

    /// Scales the children so the longest side matches `displaySpan`, then recenters.
    private static func frame(_ host: Entity) {
        let bounds = host.visualBounds(relativeTo: host)
        let longest = max(bounds.extents.x, bounds.extents.y, bounds.extents.z)
        guard longest > 0.0001 else { return }
        let scale = displaySpan / longest
        for child in host.children {
            child.scale *= SIMD3<Float>(repeating: scale)
            child.position *= scale
        }
        let fitted = host.visualBounds(relativeTo: host)
        let shift = fitted.center
        for child in host.children {
            child.position -= shift
        }
    }

    private static func sitOnFloor(_ host: Entity) {
        let bounds = host.visualBounds(relativeTo: nil)
        host.position.y -= bounds.min.y
    }
}
