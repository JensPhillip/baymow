import SwiftUI

/// Baymows logo: gåsen. To citationstegn (gåseøjne) og et næb, alene eller som hel gås.
///
/// © 2026 Jens Phillip Magnussen. Tegningen i denne fil er **ikke** udgivet under GPL. Den må kun deles som en del af en
/// uændret Baymow. Laver du din egen udgave, skal du bruge dit eget logo. Se docs/NAVN-OG-LOGO.md.
///
/// Samme tegninger som site/img/ikon.svg og den store gås på hjemmesiden, på et felt på 100 × 100 med y nedad.
enum GooseLogo {
    static let navy = Color(red: 0x17 / 255, green: 0x26 / 255, blue: 0x4A / 255)
    static let sky = Color(red: 0xDC / 255, green: 0xE6 / 255, blue: 0xF2 / 255)
    static let beakColor = Color(red: 0xF5 / 255, green: 0x8A / 255, blue: 0x2B / 255)

    static let eyes = pair(x: (35.5, 67.5), y: 23, size: 1)

    static let beak = Path { path in
        path.move(to: CGPoint(x: 50, y: 53))
        for (end, first, second) in [
            ((66.0, 60.8), (56.0, 53.0), (60.0, 58.5)), ((83, 65.5), (72.5, 63.3), (80.5, 60.5)),
            ((50, 87.5), (85, 78.5), (68.5, 87.5)), ((17, 65.5), (31.5, 87.5), (15, 78.5)),
            ((34, 60.8), (19.5, 60.5), (27.5, 63.3)), ((50, 53), (40, 58.5), (44, 53)),
        ] {
            path.addCurve(to: CGPoint(x: end.0, y: end.1), control1: CGPoint(x: first.0, y: first.1),
                          control2: CGPoint(x: second.0, y: second.1))
        }
        path.closeSubpath()
    }

    // MARK: Den store gås

    /// Hoved og hals. Halsen går ud over kanten forneden.
    static let head = Path { path in
        path.move(to: CGPoint(x: 33, y: 110))
        for (end, first, second) in [
            ((33.0, 65.0), (36.0, 94.0), (36.0, 80.0)), ((28, 34), (29.5, 51), (27.5, 42)), ((50, 5), (29.5, 16), (38, 5)),
            ((72, 34), (62, 5), (70.5, 16)), ((67, 65), (72.5, 42), (70.5, 51)), ((67, 110), (64, 80), (64, 94)),
        ] {
            path.addCurve(to: CGPoint(x: end.0, y: end.1), control1: CGPoint(x: first.0, y: first.1),
                          control2: CGPoint(x: second.0, y: second.1))
        }
        path.closeSubpath()
    }

    static let headEyes = pair(x: (42.3, 60.5), y: 25, size: 0.5926)
    static let headBeak = beak.applying(CGAffineTransform(a: 0.74, b: 0, c: 0, d: 0.72, tx: 13, ty: 9.6))

    /// To citationstegn. `x` og `y` er midten af de runde prikker.
    private static func pair(x: (CGFloat, CGFloat), y: CGFloat, size: CGFloat) -> Path {
        var path = Path()
        for x in [x.0, x.1] { path.addPath(comma, transform: CGAffineTransform(a: size, b: 0, c: 0, d: size, tx: x, ty: y)) }
        return path
    }

    private static let comma = Path { path in
        path.move(to: CGPoint(x: 10.69, y: 0))
        path.addCurve(to: CGPoint(x: -8.1, y: 29.16), control1: CGPoint(x: 10.69, y: 14.58), control2: CGPoint(x: 2.43, y: 25.11))
        path.addLine(to: CGPoint(x: -11.34, y: 22.68))
        path.addCurve(to: CGPoint(x: -0.97, y: 10.61), control1: CGPoint(x: -4.86, y: 19.44), control2: CGPoint(x: -1.62, y: 15.39))
        path.addArc(center: .zero, radius: 10.692, startAngle: .degrees(95.2), endAngle: .degrees(360), clockwise: false)
        path.closeSubpath()
    }
}
