import SwiftUI

enum BroTint: String, CaseIterable, Identifiable {
    case accent
    case cream
    case gray

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accent: "Accent"
        case .cream: "Cream"
        case .gray: "Gray"
        }
    }
}

enum BroHat: String, CaseIterable, Identifiable {
    case none
    case cap
    case beanie
    case party

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: "None"
        case .cap: "Cap"
        case .beanie: "Beanie"
        case .party: "Party"
        }
    }
}

struct BroLook: Equatable {
    var tint: BroTint
    var hat: BroHat
    var peekStretch: Double
    var sex: AthleteSex?

    static var current: BroLook {
        BroLook(
            tint: BroTint(rawValue: GymBroUserPreferences.blobTintRaw) ?? .accent,
            hat: BroHat(rawValue: GymBroUserPreferences.blobHatRaw) ?? .none,
            peekStretch: GymBroUserPreferences.blobPeekStretch,
            sex: GymBroUserPreferences.athleteSex
        )
    }

    func palette(dark: Bool) -> (face: Color, side: Color, lip: Color, hat: Color, brim: Color) {
        switch tint {
        case .cream:
            let face = Color(red: dark ? 0.93 : 0.96, green: dark ? 0.91 : 0.94, blue: dark ? 0.86 : 0.90)
            let side = Color(red: dark ? 0.72 : 0.85, green: dark ? 0.68 : 0.82, blue: dark ? 0.60 : 0.76)
            return (face, side, face, side, Color(red: 0.25, green: 0.27, blue: 0.32))
        case .gray:
            let face = Color(red: dark ? 0.62 : 0.78, green: dark ? 0.64 : 0.79, blue: dark ? 0.68 : 0.82)
            let side = Color(red: dark ? 0.38 : 0.56, green: dark ? 0.40 : 0.58, blue: dark ? 0.44 : 0.62)
            return (face, side, face, side, Color(red: 0.22, green: 0.24, blue: 0.28))
        case .accent:
            if sex == .woman {
                let face = Color(red: dark ? 0.96 : 0.99, green: dark ? 0.55 : 0.72, blue: dark ? 0.68 : 0.80)
                let side = Color(red: 0.86, green: 0.28, blue: 0.48)
                return (face, side, face, side, Color(red: 0.55, green: 0.12, blue: 0.28))
            }
            let face = Color(red: dark ? 0.62 : 0.78, green: dark ? 0.74 : 0.84, blue: dark ? 0.98 : 0.98)
            let side = Color(red: 0.28, green: 0.42, blue: 0.90)
            return (face, side, face, side, Color(red: 0.12, green: 0.22, blue: 0.55))
        }
    }
}

enum BroHatArt {
    static func draw(
        _ hat: BroHat,
        on face: CGRect,
        shift: CGSize = .zero,
        fill: Color,
        brim: Color,
        in context: inout GraphicsContext
    ) {
        guard hat != .none else { return }
        var context = context
        context.translateBy(x: shift.width, y: shift.height)
        switch hat {
        case .none:
            break
        case .cap:
            let crown = CGRect(
                x: face.minX + face.width * 0.16,
                y: face.minY - face.height * 0.2,
                width: face.width * 0.52,
                height: face.height * 0.26
            )
            context.fill(Path(roundedRect: crown, cornerRadius: crown.height * 0.46), with: .color(fill))
            let visor = CGRect(
                x: face.midX - face.width * 0.02,
                y: face.minY - face.height * 0.03,
                width: face.width * 0.5,
                height: face.height * 0.11
            )
            context.fill(Path(ellipseIn: visor), with: .color(brim))
        case .beanie:
            let wool = CGRect(
                x: face.minX + face.width * 0.08,
                y: face.minY - face.height * 0.18,
                width: face.width * 0.84,
                height: face.height * 0.3
            )
            context.fill(Path(roundedRect: wool, cornerRadius: wool.height * 0.48), with: .color(fill))
            let pom = CGRect(
                x: face.midX - face.width * 0.09,
                y: face.minY - face.height * 0.3,
                width: face.width * 0.18,
                height: face.width * 0.18
            )
            context.fill(Path(ellipseIn: pom), with: .color(brim))
        case .party:
            var cone = Path()
            cone.move(to: CGPoint(x: face.midX, y: face.minY - face.height * 0.46))
            cone.addLine(to: CGPoint(x: face.midX - face.width * 0.24, y: face.minY + face.height * 0.02))
            cone.addLine(to: CGPoint(x: face.midX + face.width * 0.24, y: face.minY + face.height * 0.02))
            cone.closeSubpath()
            context.fill(cone, with: .color(fill))
            let band = CGRect(
                x: face.midX - face.width * 0.26,
                y: face.minY - face.height * 0.02,
                width: face.width * 0.52,
                height: face.height * 0.07
            )
            context.fill(Path(roundedRect: band, cornerRadius: 2), with: .color(brim))
        }
    }
}

/// Static Bro for Live Activities and other places that cannot run the soft cube.
struct BroMark: View {
    var size: CGFloat = 28
    var look: BroLook = .current

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let colors = look.palette(dark: colorScheme == .dark)
        Canvas { context, canvas in
            let side = min(canvas.width, canvas.height)
            let body = CGRect(
                x: (canvas.width - side) / 2 + side * 0.08,
                y: (canvas.height - side) / 2 + side * 0.1,
                width: side * 0.74,
                height: side * 0.74
            )
            let radius = side * 0.22
            let back = body.offsetBy(dx: side * 0.05, dy: side * 0.05)
            context.fill(Path(roundedRect: back, cornerRadius: radius), with: .color(colors.side))
            context.fill(Path(roundedRect: body, cornerRadius: radius), with: .color(colors.face))
            let eyeY = body.minY + body.height * 0.38
            let eye = side * 0.11
            let pupil = side * 0.045
            for dx in [-body.width * 0.18, body.width * 0.18] {
                let eyeRect = CGRect(x: body.midX + dx - eye / 2, y: eyeY, width: eye, height: eye * 1.15)
                context.fill(Path(ellipseIn: eyeRect), with: .color(.white))
                let dot = CGRect(x: eyeRect.midX - pupil / 2 + 1, y: eyeRect.midY - pupil / 2, width: pupil, height: pupil * 1.2)
                context.fill(Path(ellipseIn: dot), with: .color(Color(red: 0.12, green: 0.11, blue: 0.1)))
            }
            BroHatArt.draw(look.hat, on: body, fill: colors.hat, brim: colors.brim, in: &context)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
