import SwiftUI

extension Notification.Name {
    /// Posted when the user newly collects an attraction (first check-in
    /// for the current trip). ContentView listens and shows a burst.
    static let parkCelebration = Notification.Name("ParkCelebration")
}

/// Short sparkle burst: gold stars + pastel dots fly out from the centre
/// and fade (~1.2s). Non-interactive; the parent shows it and removes it
/// after ~1.4s. Never blocks input.
struct CelebrationView: View {
    @State private var burst = false

    private struct Particle {
        let angle: Double
        let distance: CGFloat
        let size: CGFloat
        let color: Color
        let isStar: Bool
    }

    /// Deterministic burst (seeded LCG): 16 particles in all directions.
    private static let particles: [Particle] = {
        var seed: UInt64 = 1201
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
        }
        let colors: [Color] = [ParkTheme.gold, ParkTheme.rose, ParkTheme.accent, ParkTheme.mint, ParkTheme.sky]
        return (0..<16).map { index in
            Particle(
                angle: Double(index) / 16.0 * 360.0 + next() * 20,
                distance: CGFloat(70 + next() * 90),
                size: CGFloat(7 + next() * 9),
                color: colors[index % colors.count],
                isStar: index % 3 != 2
            )
        }
    }()

    var body: some View {
        ZStack {
            ForEach(Array(Self.particles.enumerated()), id: \.offset) { _, particle in
                Group {
                    if particle.isStar {
                        SparkleShape().fill(particle.color)
                    } else {
                        Circle().fill(particle.color)
                    }
                }
                .frame(width: particle.size, height: particle.size)
                .offset(
                    x: burst ? cos(particle.angle * .pi / 180) * particle.distance : 0,
                    y: burst ? sin(particle.angle * .pi / 180) * particle.distance : 0
                )
                .scaleEffect(burst ? 0.4 : 1.0)
                .opacity(burst ? 0 : 1)
                .animation(.easeOut(duration: 1.15), value: burst)
            }
            // Centre sparkle that pops.
            SparkleShape()
                .fill(ParkTheme.gold)
                .frame(width: 34, height: 34)
                .scaleEffect(burst ? 1.6 : 0.6)
                .opacity(burst ? 0 : 1)
                .animation(.easeOut(duration: 0.9), value: burst)
        }
        .onAppear { burst = true }
        .allowsHitTesting(false)
    }
}
