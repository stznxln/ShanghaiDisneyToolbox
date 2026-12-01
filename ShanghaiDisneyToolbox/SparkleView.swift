import SwiftUI

/// 4-point sparkle shape (a star with pinched sides).
struct SparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.22
        // 8 points alternating outer/inner, starting at the top.
        let points: [(CGFloat, CGFloat)] = [
            (0, -outer),
            (inner * 0.35, -inner * 0.35),
            (outer, 0),
            (inner * 0.35, inner * 0.35),
            (0, outer),
            (-inner * 0.35, inner * 0.35),
            (-outer, 0),
            (-inner * 0.35, -inner * 0.35),
        ]
        var path = Path()
        path.move(to: CGPoint(x: cx + points[0].0, y: cy + points[0].1))
        for point in points.dropFirst() {
            path.addLine(to: CGPoint(x: cx + point.0, y: cy + point.1))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Twinkling stars

/// A few dozen small sparkles at fixed pseudo-random positions, each
/// gently fading in and out on a slow staggered loop. Animations start on
/// appear and stop when the view disappears (tab switch).
struct TwinkleStars: View {
    @State private var twinkle = false

    private struct Star {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let opacity: Double
        let duration: Double
        let delay: Double
        let isGold: Bool
    }

    /// Deterministic layout (seeded LCG), so stars don't jump on redraw.
    private static let stars: [Star] = {
        var seed: UInt64 = 20261130
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
        }
        return (0..<26).map { index in
            Star(
                x: CGFloat(next()),
                y: CGFloat(next() * 0.55),
                size: CGFloat(4 + next() * 7),
                opacity: 0.35 + next() * 0.5,
                duration: 1.4 + next() * 1.6,
                delay: next() * 2.0,
                isGold: index % 4 == 0
            )
        }
    }()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(Self.stars.enumerated()), id: \.offset) { _, star in
                    SparkleShape()
                        .fill(star.isGold ? ParkTheme.gold : Color.white)
                        .frame(width: star.size, height: star.size)
                        .opacity(twinkle ? star.opacity : 0.08)
                        .scaleEffect(twinkle ? 1.0 : 0.55)
                        .animation(
                            .easeInOut(duration: star.duration)
                                .repeatForever(autoreverses: true)
                                .delay(star.delay),
                            value: twinkle
                        )
                        .position(x: star.x * geo.size.width, y: star.y * geo.size.height)
                }
            }
        }
        .onAppear { twinkle = true }
        .onDisappear { twinkle = false }
    }
}

// MARK: - Drifting clouds

/// A soft cloud made of overlapping ellipses.
private struct CloudShape: View {
    var body: some View {
        ZStack {
            Ellipse().frame(width: 62, height: 30).offset(x: -22, y: 5)
            Ellipse().frame(width: 52, height: 34).offset(x: 0, y: -3)
            Ellipse().frame(width: 56, height: 28).offset(x: 24, y: 6)
            Ellipse().frame(width: 96, height: 20).offset(y: 10)
        }
    }
}

/// Three soft white clouds swaying gently side to side (no hard jumps:
/// the offset animates back and forth). Starts on appear, stops on disappear.
struct DriftingClouds: View {
    @State private var sway = false

    private struct CloudSpec {
        let x: CGFloat
        let y: CGFloat
        let scale: CGFloat
        let opacity: Double
        let duration: Double
        let offset: CGFloat
    }

    private static let clouds: [CloudSpec] = [
        CloudSpec(x: 0.24, y: 0.07, scale: 1.0, opacity: 0.55, duration: 26, offset: 26),
        CloudSpec(x: 0.72, y: 0.16, scale: 0.7, opacity: 0.45, duration: 34, offset: -20),
        CloudSpec(x: 0.45, y: 0.26, scale: 1.25, opacity: 0.4, duration: 42, offset: 32),
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(Array(Self.clouds.enumerated()), id: \.offset) { _, cloud in
                    CloudShape()
                        .foregroundStyle(Color.white.opacity(cloud.opacity))
                        .scaleEffect(cloud.scale)
                        .position(x: cloud.x * geo.size.width, y: cloud.y * geo.size.height)
                        .offset(x: sway ? cloud.offset : -cloud.offset)
                        .animation(
                            .easeInOut(duration: cloud.duration).repeatForever(autoreverses: true),
                            value: sway
                        )
                }
            }
        }
        .onAppear { sway = true }
        .onDisappear { sway = false }
    }
}

// MARK: - Combined ambience

/// Stars + clouds behind tab content. Non-interactive; cheap (a few dozen
/// small shapes, no per-frame work) and stops when the tab is off-screen.
struct ParkAmbience: View {
    var body: some View {
        ZStack {
            TwinkleStars()
            DriftingClouds()
        }
        .allowsHitTesting(false)
    }
}
