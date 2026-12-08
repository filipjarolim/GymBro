import SwiftUI

/// Soft cube from gymbro-fitness-coach `cube-mascot.tsx`, same constants and step.
enum CubeTrick: Int {
    case idle = 0
    case hop = 1
    case shake = 2
    case melt = 3
    case peek = 4
    case nod = 5
}

enum CubePattern: Int, CaseIterable, Identifiable {
    case solid = 0
    case grain = 1
    case stripes = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .solid: "Solid"
        case .grain: "Grain"
        case .stripes: "Stripes"
        }
    }
}

enum CubeFace: Sendable {
    case cream
    case gray
    case accent
}

enum CubeRest {
    static let view = 240.0
    static let reach = 96.0
    static let maxStretch = 28.0
    static let count = 20
    static let left = 58.0
    static let top = 64.0
    static let side = 124.0
    static let radius = 34.0
    static let cx = left + side / 2
    static let cy = top + side / 2
    static let grain: [(Double, Double)] = [
        (0.28, 0.3), (0.62, 0.26), (0.44, 0.48), (0.72, 0.58), (0.3, 0.68), (0.56, 0.74),
    ]

    static let built: (x: [Double], y: [Double], area: Double, lengths: [Double]) = {
        var xs: [Double] = []
        var ys: [Double] = []
        xs.reserveCapacity(count)
        ys.reserveCapacity(count)
        for index in 0 ..< count {
            let point = pointOnRoundedRect(Double(index) / Double(count))
            xs.append(point.x)
            ys.append(point.y)
        }
        var area = 0.0
        var lengths: [Double] = []
        for index in 0 ..< count {
            let next = (index + 1) % count
            area += xs[index] * ys[next] - xs[next] * ys[index]
            lengths.append(hypot(xs[next] - xs[index], ys[next] - ys[index]))
        }
        return (xs, ys, area * 0.5, lengths)
    }()

    static func pointOnRoundedRect(_ t: Double) -> (x: Double, y: Double) {
        let r = radius
        let straight = side - 2 * r
        let arc = (Double.pi / 2) * r
        let total = 2 * (straight + straight) + 4 * arc
        var d = ((t.truncatingRemainder(dividingBy: 1)) + 1).truncatingRemainder(dividingBy: 1) * total
        let right = left + side
        let bottom = top + side

        if d <= straight { return (left + r + d, top) }
        d -= straight
        if d <= arc {
            let angle = -Double.pi / 2 + (d / arc) * (Double.pi / 2)
            return (right - r + cos(angle) * r, top + r + sin(angle) * r)
        }
        d -= arc
        if d <= straight { return (right, top + r + d) }
        d -= straight
        if d <= arc {
            let angle = (d / arc) * (Double.pi / 2)
            return (right - r + cos(angle) * r, bottom - r + sin(angle) * r)
        }
        d -= arc
        if d <= straight { return (right - r - d, bottom) }
        d -= straight
        if d <= arc {
            let angle = Double.pi / 2 + (d / arc) * (Double.pi / 2)
            return (left + r + cos(angle) * r, bottom - r + sin(angle) * r)
        }
        d -= arc
        if d <= straight { return (left, bottom - r - d) }
        d -= straight
        let angle = Double.pi + (d / max(arc, 1)) * (Double.pi / 2)
        return (left + r + cos(angle) * r, top + r + sin(angle) * r)
    }
}

final class CubeSoftBody {
    var x: [Double]
    var y: [Double]
    var vx: [Double]
    var vy: [Double]
    var ox = 0.0
    var oy = 0.0
    var ovx = 0.0
    var ovy = 0.0
    var rot = 0.0
    var rv = 0.0
    var time = 0.0
    var melt = 0.0

    var handDown = 0.0
    var handX = CubeRest.cx
    var handY = CubeRest.cy
    var anchorX = CubeRest.cx
    var anchorY = CubeRest.cy

    var impulseKind = 0.0
    var impulseAge = 10.0
    var flingX = 0.0
    var flingY = 0.0
    var flingArm = 0.0
    var pattern = 0

    private var lastDate: Date?

    init() {
        x = CubeRest.built.x
        y = CubeRest.built.y
        vx = Array(repeating: 0, count: CubeRest.count)
        vy = Array(repeating: 0, count: CubeRest.count)
    }

    func play(_ trick: CubeTrick) {
        impulseKind = Double(trick.rawValue)
        impulseAge = 0
    }

    func pointerDown(x: Double, y: Double) {
        handDown = 1
        handX = x
        handY = y
        anchorX = x - ox
        anchorY = y - oy
    }

    func pointerMove(x: Double, y: Double) {
        handDown = 1
        handX = x
        handY = y
    }

    func pointerUp(vx: Double, vy: Double) {
        handDown = 0
        flingX = vx
        flingY = vy
        flingArm = 1
    }

    func advance(to date: Date) {
        if let lastDate {
            let dt = min(0.032, date.timeIntervalSince(lastDate))
            if dt > 0 {
                self.lastDate = date
                step(dt: dt)
            }
        } else {
            lastDate = date
        }
    }

    func step(dt: Double) {
        let count = CubeRest.count
        var ax = Array(repeating: 0.0, count: count)
        var ay = Array(repeating: 0.0, count: count)
        time += dt

        if flingArm != 0 {
            ovx += flingX
            ovy += flingY
            for index in 0 ..< count {
                let wave = sin(Double(index) * 0.9)
                vx[index] += flingX * 0.1 * wave
                vy[index] += flingY * 0.1 * wave
            }
            flingArm = 0
            flingX = 0
            flingY = 0
        }

        if impulseKind != 0 {
            impulseAge += dt
            if impulseKind == 1, impulseAge < 0.03 {
                ovy -= 520
                for index in 0 ..< count {
                    vy[index] -= 40 + Double(index % 4) * 18
                }
            }
            if impulseKind == 2, impulseAge < 0.48 {
                ovx += sin(impulseAge * 42) * 2200 * dt
            }
            if impulseKind == 3 {
                melt = impulseAge < 0.65 ? min(1, impulseAge * 2.6) : max(0, 1 - (impulseAge - 0.65) * 2.2)
            }
            if impulseKind == 4, impulseAge < 0.04 {
                ovx += 640
                rv += 3.1
            }
            if impulseKind == 5, impulseAge < 0.04 {
                ovy += 460
                for index in 0 ..< count where CubeRest.built.y[index] < CubeRest.cy {
                    vy[index] += 260
                }
            }
            if impulseAge > 1.35 { impulseKind = 0 }
        } else {
            melt += (0 - melt) * min(1, dt * 3)
        }

        let hold = handDown
        let travel = hypot(ox, oy)
        if hold != 0 {
            var tx = handX - anchorX
            var ty = handY - anchorY
            let reach = hypot(tx, ty)
            if reach > CubeRest.reach {
                tx = (tx / reach) * CubeRest.reach
                ty = (ty / reach) * CubeRest.reach
            }
            ovx += (tx - ox) * 240 * dt
            ovy += (ty - oy) * 240 * dt
        } else {
            let home = 64 + travel * 0.16
            ovx += -ox * home * dt
            ovy += -oy * home * dt
        }
        ovx *= exp(-2.6 * dt)
        ovy *= exp(-2.6 * dt)
        ox += ovx * dt
        oy += ovy * dt
        let gone = hypot(ox, oy)
        if gone > CubeRest.reach {
            ox *= CubeRest.reach / gone
            oy *= CubeRest.reach / gone
            let nx = ox / CubeRest.reach
            let ny = oy / CubeRest.reach
            let outward = ovx * nx + ovy * ny
            if outward > 0 {
                ovx -= outward * nx
                ovy -= outward * ny
            }
        }

        let aim = hold != 0
            ? max(-0.4, min(0.4, -(handX - (CubeRest.cx + ox)) / 220))
            : max(-0.28, min(0.28, -ovx / 1100))
        rv += (aim - rot) * 36 * dt
        rv *= exp(-4.2 * dt)
        rot += rv * dt

        let fingerX = hold != 0 ? handX : CubeRest.cx + ox
        let fingerY = hold != 0 ? handY : CubeRest.cy + oy
        let undoC = cos(-rot)
        let undoS = sin(-rot)
        let undoX = fingerX - ox - CubeRest.cx
        let undoY = fingerY - oy - CubeRest.cy
        let localX = CubeRest.cx + undoX * undoC - undoY * undoS
        let localY = CubeRest.cy + undoX * undoS + undoY * undoC
        let speed = hypot(ovx, ovy)
        let stretch = min(speed / 1500, 0.14)
        let ux = speed > 12 ? ovx / speed : 1
        let uy = speed > 12 ? ovy / speed : 0
        let breathe = 1 + sin(time * 2.15) * 0.018
        let stiffness = 62 * (1 - melt * 0.75)

        for index in 0 ..< count {
            let dx = CubeRest.built.x[index] - CubeRest.cx
            let dy = CubeRest.built.y[index] - CubeRest.cy
            let along = dx * ux + dy * uy
            let px = dx - along * ux
            let py = dy - along * uy
            let scaleAlong = breathe * (1 + stretch)
            let scalePerp = breathe * (1 - stretch * 0.7)
            var tx = CubeRest.cx + along * scaleAlong * ux + px * scalePerp
            var ty = CubeRest.cy + along * scaleAlong * uy + py * scalePerp
            if hold != 0 {
                let dist = hypot(x[index] - localX, y[index] - localY)
                let fall = exp(-(dist * dist) / (62 * 62))
                tx += (CubeRest.cx - tx) * fall * 0.34
                ty += (CubeRest.cy - ty) * fall * 0.34
            }
            let lag = 0.78 + Double(index % 5) * 0.055
            ax[index] += (tx - x[index]) * stiffness * lag
            ay[index] += (ty - y[index]) * stiffness * lag + melt * 720
        }

        for index in 0 ..< count {
            let next = (index + 1) % count
            let ex = x[next] - x[index]
            let ey = y[next] - y[index]
            let dist = hypot(ex, ey)
            let safe = dist == 0 ? 1 : dist
            let force = (safe - CubeRest.built.lengths[index]) * 28
            let px = (ex / safe) * force
            let py = (ey / safe) * force
            ax[index] += px
            ay[index] += py
            ax[next] -= px
            ay[next] -= py
        }

        let decay = exp(-(7.2 - melt * 2.4) * dt)
        for index in 0 ..< count {
            vx[index] = (vx[index] + ax[index] * dt) * decay
            vy[index] = (vy[index] + ay[index] * dt) * decay
        }

        var area = 0.0
        for index in 0 ..< count {
            let next = (index + 1) % count
            area += x[index] * y[next] - x[next] * y[index]
        }
        area *= 0.5
        let pressure = (CubeRest.built.area - area) * 0.045
        for index in 0 ..< count {
            let next = (index + 1) % count
            let ex = x[next] - x[index]
            let ey = y[next] - y[index]
            let len = hypot(ex, ey)
            let safe = len == 0 ? 1 : len
            let nx = ey / safe
            let ny = -ex / safe
            vx[index] += nx * pressure
            vy[index] += ny * pressure
            vx[next] += nx * pressure
            vy[next] += ny * pressure
        }

        for index in 0 ..< count {
            x[index] += vx[index] * dt
            y[index] += vy[index] * dt
            if !x[index].isFinite || !y[index].isFinite {
                x[index] = CubeRest.built.x[index]
                y[index] = CubeRest.built.y[index]
                vx[index] = 0
                vy[index] = 0
                continue
            }
            let dx = x[index] - CubeRest.built.x[index]
            let dy = y[index] - CubeRest.built.y[index]
            let dist = hypot(dx, dy)
            if dist > CubeRest.maxStretch {
                let scale = CubeRest.maxStretch / dist
                x[index] = CubeRest.built.x[index] + dx * scale
                y[index] = CubeRest.built.y[index] + dy * scale
                let nx = dx / dist
                let ny = dy / dist
                let outward = vx[index] * nx + vy[index] * ny
                if outward > 0 {
                    vx[index] -= outward * nx
                    vy[index] -= outward * ny
                }
            }
        }
    }

    func place(_ px: Double, _ py: Double) -> (x: Double, y: Double) {
        let dx = px - CubeRest.cx
        let dy = py - CubeRest.cy
        let c = cos(rot)
        let s = sin(rot)
        return (CubeRest.cx + dx * c - dy * s + ox, CubeRest.cy + dx * s + dy * c + oy)
    }

    func outline(shiftX: Double = 0, shiftY: Double = 0) -> Path {
        var path = Path()
        let count = CubeRest.count
        for index in 0 ..< count {
            let prev = (index - 1 + count) % count
            let next = (index + 1) % count
            let start = place(x[prev], y[prev])
            let point = place(x[index], y[index])
            let end = place(x[next], y[next])
            let from = CGPoint(x: (start.x + point.x) * 0.5 + shiftX, y: (start.y + point.y) * 0.5 + shiftY)
            let to = CGPoint(x: (point.x + end.x) * 0.5 + shiftX, y: (point.y + end.y) * 0.5 + shiftY)
            let control = CGPoint(x: point.x + shiftX, y: point.y + shiftY)
            if index == 0 {
                path.move(to: from)
            }
            path.addQuadCurve(to: to, control: control)
        }
        path.closeSubpath()
        return path
    }

    func bounds() -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        var minX = 1000.0
        var minY = 1000.0
        var maxX = -1000.0
        var maxY = -1000.0
        for index in 0 ..< CubeRest.count {
            let point = place(x[index], y[index])
            minX = min(minX, point.x)
            minY = min(minY, point.y)
            maxX = max(maxX, point.x)
            maxY = max(maxY, point.y)
        }
        return (minX, minY, maxX, maxY)
    }

    func patternPath() -> Path {
        var path = Path()
        guard pattern != 0 else { return path }
        let box = bounds()
        let width = max(8, box.maxX - box.minX)
        let height = max(8, box.maxY - box.minY)
        if pattern == 2 {
            for stripe in 1 ... 4 {
                let y = box.minY + height * (Double(stripe) / 5)
                path.move(to: CGPoint(x: box.minX + width * 0.12, y: y))
                path.addLine(to: CGPoint(x: box.maxX - width * 0.12, y: y))
            }
            return path
        }
        for spot in CubeRest.grain {
            let x = box.minX + width * spot.0
            let y = box.minY + height * spot.1
            path.addEllipse(in: CGRect(x: x - 3.2, y: y - 3.2, width: 6.4, height: 6.4))
        }
        return path
    }

    func displacement() -> (x: Double, y: Double) {
        var dx = 0.0
        var dy = 0.0
        for index in 0 ..< CubeRest.count {
            dx += x[index] - CubeRest.built.x[index]
            dy += y[index] - CubeRest.built.y[index]
        }
        return (dx / Double(CubeRest.count), dy / Double(CubeRest.count))
    }

    func eye(offset: Double, pupil: Bool) -> (cx: Double, cy: Double, rx: Double, ry: Double) {
        let shift = displacement()
        let point = place(CubeRest.cx + offset + shift.x, CubeRest.cy - 8 + shift.y)
        let phase = time.truncatingRemainder(dividingBy: 3.8)
        let blink = phase > 0.08 && phase < 0.16 ? 0.16 : 1.0
        let lookX = max(-5, min(5, (handDown != 0 ? handX - point.x : ovx) / 70))
        let lookY = max(-3.5, min(3.5, (handDown != 0 ? handY - point.y : ovy) / 90))
        return (
            point.x + (pupil ? lookX : 0),
            point.y + (pupil ? lookY : 0),
            pupil ? 4.8 : 11,
            (pupil ? 5.6 : 12.6) * blink
        )
    }
}

struct CubeMascot: View {
    var size: CGFloat = 220
    var pattern: CubePattern = .solid
    var trick: CubeTrick = .idle
    var animates: Bool = true
    var interactive: Bool = true
    /// Nil uses the marshmallow chosen in settings.
    var face: CubeFace? = nil
    var hat: BroHat? = nil
    var usesSettings: Bool = true

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(GymBroTheme.self) private var theme
    @State private var sim = CubeSoftBody()
    @State private var dragging = false

    private var resolvedFace: CubeFace {
        if let face { return face }
        return usesSettings ? theme.blobFace : .cream
    }

    private var resolvedHat: BroHat {
        hat ?? theme.blobHat
    }

    private var resolvedPattern: CubePattern {
        usesSettings ? .solid : pattern
    }

    var body: some View {
        let paused = !animates || (reduceMotion && !dragging)
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: paused)) { timeline in
            CubeMascotFrame(
                sim: sim,
                date: timeline.date,
                paused: paused,
                pattern: resolvedPattern,
                colorScheme: colorScheme,
                face: resolvedFace,
                hat: resolvedHat,
                sex: theme.sex,
                size: size
            )
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .modifier(CubeDragModifier(enabled: interactive, size: size, sim: sim, dragging: $dragging))
        .accessibilityLabel(Text("Cube mascot"))
        .onAppear {
            sim.pattern = resolvedPattern.rawValue
            sim.play(trick)
        }
        .onChange(of: trick) { _, next in
            sim.play(next)
        }
        .onChange(of: pattern) { _, next in
            sim.pattern = next.rawValue
        }
    }

}

private struct CubeMascotFrame: View {
    var sim: CubeSoftBody
    var date: Date
    var paused: Bool
    var pattern: CubePattern
    var colorScheme: ColorScheme
    var face: CubeFace
    var hat: BroHat
    var sex: AthleteSex?
    var size: CGFloat

    var body: some View {
        let _ = prepare()
        Canvas { context, _ in
            drawCube(
                sim,
                pattern: pattern,
                colorScheme: colorScheme,
                face: face,
                hat: hat,
                sex: sex,
                size: size,
                in: context
            )
        }
    }

    private func prepare() {
        sim.pattern = pattern.rawValue
        if !paused {
            sim.advance(to: date)
        }
    }
}

private struct CubeDragModifier: ViewModifier {
    var enabled: Bool
    var size: CGFloat
    var sim: CubeSoftBody
    @Binding var dragging: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.highPriorityGesture(drag)
        } else {
            content
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let scale = CubeRest.view / size
                let x = value.location.x * scale
                let y = value.location.y * scale
                if !dragging {
                    dragging = true
                    sim.pointerDown(x: x, y: y)
                } else {
                    sim.pointerMove(x: x, y: y)
                }
            }
            .onEnded { value in
                let scale = CubeRest.view / size
                sim.pointerUp(vx: value.velocity.width * scale, vy: value.velocity.height * scale)
                dragging = false
            }
    }
}

private func drawCube(
    _ sim: CubeSoftBody,
    pattern: CubePattern,
    colorScheme: ColorScheme,
    face: CubeFace,
    hat: BroHat,
    sex: AthleteSex?,
    size: CGFloat,
    in context: GraphicsContext
) {
    let dark = colorScheme == .dark
    let ink = Color(red: dark ? 0.980 : 0.110, green: dark ? 0.980 : 0.098, blue: dark ? 0.965 : 0.090)
    let body = cubeBodyColors(face: face, sex: sex, dark: dark)
    let faceColor = body.face
    let side = body.side
    let lip = body.lip
    let mark = ink.opacity(dark ? 0.42 : 0.38)
    let scale = size / CubeRest.view
    var context = context
    context.scaleBy(x: scale, y: scale)

    let shadowOpacity = 0.14 * (1 - min(max(-sim.oy, 0) / 90, 0.65))
    let shadow = sim.shadowEllipse()
    context.fill(shadow, with: .color((dark ? Color.black : Color(red: 0.110, green: 0.098, blue: 0.090)).opacity(shadowOpacity)))
    context.fill(sim.outline(shiftX: 7, shiftY: 9), with: .color(side))
    context.fill(sim.outline(), with: .color(faceColor))
    context.stroke(sim.outline(), with: .color(lip), lineWidth: 7)
    let faceRect = CGRect(x: CubeRest.left, y: CubeRest.top, width: CubeRest.side, height: CubeRest.side)
    BroHatArt.draw(
        hat,
        on: faceRect,
        shift: CGSize(width: sim.ox * 0.35, height: sim.oy * 0.35),
        fill: body.hat,
        brim: body.brim,
        in: &context
    )
    let marks = sim.patternPath()
    if pattern == .grain {
        context.fill(marks, with: .color(mark))
    } else if pattern == .stripes {
        context.stroke(marks, with: .color(mark), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }
    let white = Color(red: 1, green: 0.988, blue: 0.973)
    context.fill(cubeEye(sim.eye(offset: -20, pupil: false)), with: .color(white))
    context.fill(cubeEye(sim.eye(offset: 20, pupil: false)), with: .color(white))
    context.fill(cubeEye(sim.eye(offset: -20, pupil: true)), with: .color(ink))
    context.fill(cubeEye(sim.eye(offset: 20, pupil: true)), with: .color(ink))
}

private func cubeBodyColors(face: CubeFace, sex: AthleteSex?, dark: Bool) -> (face: Color, side: Color, lip: Color, hat: Color, brim: Color) {
    let look = BroLook(
        tint: face == .accent ? .accent : (face == .gray ? .gray : .cream),
        hat: .none,
        peekStretch: 0,
        sex: sex
    )
    let palette = look.palette(dark: dark)
    return (palette.face, palette.side, palette.lip, palette.hat, palette.brim)
}

private func cubeEye(_ eye: (cx: Double, cy: Double, rx: Double, ry: Double)) -> Path {
    Path(ellipseIn: CGRect(x: eye.cx - eye.rx, y: eye.cy - eye.ry, width: eye.rx * 2, height: eye.ry * 2))
}

private extension CubeSoftBody {
    func shadowEllipse() -> Path {
        let cx = CubeRest.cx + ox * 0.22
        let cy = CubeRest.top + CubeRest.side + 28
        let rx = 40 + min(abs(ox), 24) * 0.15
        let ry = 7 + max(0, oy) * 0.02
        return Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }
}

extension BroMood {
    var cubeTrick: CubeTrick {
        switch self {
        case .idle: .idle
        case .training: .shake
        case .resting: .melt
        case .celebrate: .hop
        case .coach: .nod
        }
    }
}
