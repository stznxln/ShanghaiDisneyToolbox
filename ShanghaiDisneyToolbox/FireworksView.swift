import SwiftUI

/// Periodic firework bursts for the 烟花之夜 theme: an expanding ring +
/// radiating particles, fading over ~1.2s, a new burst every ~2.5s, at
/// most 3 bursts alive. Cheap (a timer + a few dozen small shapes) and
/// stops when the view disappears (tab switch).

struct FireworksView: View {
    @State private var bursts: [FireworkBurst] = []
    @State private var nextId = 0

    private let timer = Timer.publish(every: 2.5, on: .main, in: .common).autoconnect()

    /// Fixed burst spots (relative position) — deterministic, so bursts
    /// don't jump around.
    private static let spots: [(x: CGFloat, y: CGFloat)] = [
        (0.22, 0.24), (0.74, 0.32), (0.5, 0.18), (0.86, 0.52), (0.3, 0.48),
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(bursts) { burst in
                    FireworkBurstView(burst: burst)
                        .position(
                            x: burst.spot.x * geo.size.width,
                            y: burst.spot.y * geo.size.height
                        )
                }
            }
        }
        .onReceive(timer) { _ in spawnBurst() }
        .onAppear { spawnBurst() }
        .allowsHitTesting(false)
    }

    private func spawnBurst() {
        let id = nextId
        nextId += 1
        let spot = Self.spots[id % Self.spots.count]
        bursts.append(FireworkBurst(id: id, spot: spot))
        if bursts.count > 3 {
            bursts.removeFirst()
        }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            bursts.removeAll { $0.id == id }
        }
    }
}

/// One burst: id + spot. Particles are derived deterministically from
/// the id (seeded LCG), so the burst looks the same every time it spawns.
private struct FireworkBurst: Identifiable {
    let id: Int
    let spot: (x: CGFloat, y: CGFloat)

    struct Particle: Identifiable {
        let id: Int
        let angle: Double
        let distance: CGFloat
        let size: CGFloat
        let colorIndex: Int
        let isStar: Bool
    }

    /// Bright firework colors — fixed, not theme colors (fireworks are
    /// fireworks in every theme).
    static let colors: [Color] = [
        Color(red: 0.988, green: 0.827, blue: 0.302), // gold
        Color(red: 0.957, green: 0.447, blue: 0.714), // rose
        Color(red: 0.220, green: 0.741, blue: 0.973), // sky
        Color(red: 0.204, green: 0.827, blue: 0.600), // mint
        Color(red: 0.753, green: 0.518, blue: 0.988), // violet
    ]

    var particles: [Particle] {
        var seed: UInt64 = 1202 &+ UInt64(id &* 97)
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
        }
        return (0..<10).map { index in
            Particle(
                id: index,
                angle: Double(index) / 10.0 * 360.0 + next() * 24,
                distance: CGFloat(42 + next() * 48),
                size: CGFloat(4 + next() * 5),
                colorIndex: index % Self.colors.count,
                isStar: index % 3 != 2
            )
        }
    }
}

private struct FireworkBurstView: View {
    let burst: FireworkBurst
    @State private var exploded = false

    var body: some View {
        ZStack {
            // Expanding ring.
            Circle()
                .stroke(burstColor.opacity(0.7), lineWidth: 2)
                .frame(width: 26, height: 26)
                .scaleEffect(exploded ? 3.4 : 0.4)
                .opacity(exploded ? 0 : 0.9)
            // Radiating particles.
            ForEach(burst.particles) { particle in
                Group {
                    if particle.isStar {
                        SparkleShape().fill(FireworkBurst.colors[particle.colorIndex])
                    } else {
                        Circle().fill(FireworkBurst.colors[particle.colorIndex])
                    }
                }
                .frame(width: particle.size, height: particle.size)
                .offset(
                    x: exploded ? cos(particle.angle * .pi / 180) * particle.distance : 0,
                    y: exploded ? sin(particle.angle * .pi / 180) * particle.distance : 0
                )
                .opacity(exploded ? 0 : 1)
            }
        }
        .animation(.easeOut(duration: 1.2), value: exploded)
        .onAppear { exploded = true }
    }

    private var burstColor: Color {
        FireworkBurst.colors[burst.id % FireworkBurst.colors.count]
    }
}
