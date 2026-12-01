import SwiftUI

/// Generic fairytale castle silhouette — an original shape (pointed spires,
/// central keep, side turrets, crenellated walls), not a copy of any
/// real-world or theme-park castle. Filled with a soft lavender.
struct CastleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w * x, y: h * y) }

        var path = Path()
        path.move(to: p(0.06, 1.0))
        // Left outer wall up to the left turret.
        path.addLine(to: p(0.06, 0.62))
        // Left turret: body + spire.
        path.addLine(to: p(0.13, 0.62))
        path.addLine(to: p(0.13, 0.40))
        path.addLine(to: p(0.205, 0.24))
        path.addLine(to: p(0.28, 0.40))
        path.addLine(to: p(0.28, 0.62))
        // Crenellated wall to the central keep.
        path.addLine(to: p(0.36, 0.62))
        path.addLine(to: p(0.36, 0.56))
        path.addLine(to: p(0.40, 0.56))
        path.addLine(to: p(0.40, 0.62))
        // Central keep + main spire.
        path.addLine(to: p(0.40, 0.34))
        path.addLine(to: p(0.45, 0.34))
        path.addLine(to: p(0.45, 0.28))
        path.addLine(to: p(0.50, 0.06))
        path.addLine(to: p(0.55, 0.28))
        path.addLine(to: p(0.55, 0.34))
        path.addLine(to: p(0.60, 0.34))
        path.addLine(to: p(0.60, 0.62))
        // Crenellated wall to the right turret.
        path.addLine(to: p(0.64, 0.62))
        path.addLine(to: p(0.64, 0.56))
        path.addLine(to: p(0.68, 0.56))
        path.addLine(to: p(0.68, 0.62))
        // Right turret: body + spire.
        path.addLine(to: p(0.72, 0.62))
        path.addLine(to: p(0.72, 0.40))
        path.addLine(to: p(0.795, 0.24))
        path.addLine(to: p(0.87, 0.40))
        path.addLine(to: p(0.87, 0.62))
        path.addLine(to: p(0.94, 0.62))
        path.addLine(to: p(0.94, 1.0))
        path.closeSubpath()
        return path
    }
}

/// Decorative castle silhouette for headers. Color/opacity follow the
/// active theme (lavender 0.30 for 梦幻童话， light lavender 0.45 for
/// 烟花之夜， sky blue 0.35 for 活力乐园).
struct CastleSilhouette: View {
    var color: Color = ParkTheme.castleColor
    var opacity: Double = ParkTheme.castleOpacity

    var body: some View {
        CastleShape()
            .fill(color.opacity(opacity))
    }
}
