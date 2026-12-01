import SwiftUI

/// 梦幻童话 pastel theme — soft lavender / blush pink / mint sky,
/// deep-plum ink text, springy motion. Visual only: no data, no logic.
///
/// Palette (exact values):
/// - skyTop #E9E4FF lavender, skyMid #FDE8F3 blush pink,
///   skyBottom #E9FBF2 mint cream, cream #FFF8E7 warm cream
/// - accent #A78BFA lavender-violet, rose #F9A8D4, mint #6EE7B7,
///   gold #FCD34D, sky #93C5FD, ink #3B2F4A deep plum
enum ParkTheme {
    // MARK: - Palette

    static let skyTop = Color(red: 0.914, green: 0.894, blue: 1.0)      // #E9E4FF
    static let skyMid = Color(red: 0.992, green: 0.910, blue: 0.953)     // #FDE8F3
    static let skyBottom = Color(red: 0.914, green: 0.984, blue: 0.949)  // #E9FBF2
    static let cream = Color(red: 1.0, green: 0.973, blue: 0.906)        // #FFF8E7
    static let accent = Color(red: 0.655, green: 0.545, blue: 0.980)     // #A78BFA
    static let rose = Color(red: 0.976, green: 0.659, blue: 0.831)       // #F9A8D4
    static let mint = Color(red: 0.431, green: 0.906, blue: 0.718)       // #6EE7B7
    static let gold = Color(red: 0.988, green: 0.827, blue: 0.302)       // #FCD34D
    static let sky = Color(red: 0.576, green: 0.773, blue: 0.992)        // #93C5FD
    static let ink = Color(red: 0.231, green: 0.184, blue: 0.290)        // #3B2F4A

    /// Pastel sky: lavender → blush pink → mint cream, top to bottom.
    static var parkSkyGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: skyTop, location: 0),
                .init(color: skyMid, location: 0.45),
                .init(color: skyBottom, location: 1),
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Land colors

    /// Soft tint per land (chips, collected-row backgrounds).
    static func landTint(for land: String) -> Color {
        switch land {
        case "探险岛": return Color(red: 0.820, green: 0.980, blue: 0.898)   // leaf green
        case "宝藏湾": return Color(red: 0.800, green: 0.984, blue: 0.945)   // teal
        case "梦幻世界": return Color(red: 0.988, green: 0.906, blue: 0.953) // rose
        case "明日世界": return Color(red: 0.878, green: 0.949, blue: 1.0)   // sky blue
        case "迪士尼·皮克斯玩具总动员": return Color(red: 0.878, green: 0.906, blue: 1.0) // periwinkle
        case "奇想花园": return Color(red: 0.929, green: 0.914, blue: 0.996) // lavender
        default: return Color(red: 0.929, green: 0.914, blue: 0.996)
        }
    }

    /// Deeper tone per land (dots, rings, small marks — readable on pastel).
    static func landColor(for land: String) -> Color {
        switch land {
        case "探险岛": return Color(red: 0.063, green: 0.725, blue: 0.506)   // leaf green
        case "宝藏湾": return Color(red: 0.078, green: 0.722, blue: 0.651)   // teal
        case "梦幻世界": return Color(red: 0.925, green: 0.286, blue: 0.600) // rose
        case "明日世界": return Color(red: 0.220, green: 0.741, blue: 0.973) // sky blue
        case "迪士尼·皮克斯玩具总动员": return Color(red: 0.506, green: 0.549, blue: 0.973) // periwinkle
        case "奇想花园": return accent                                       // lavender
        default: return accent
        }
    }

    // MARK: - Expense categories

    /// Pastel circle color per expense category.
    static func categoryColor(for category: ExpenseCategory) -> Color {
        switch category {
        case .food: return Color(red: 0.925, green: 0.286, blue: 0.600)      // rose
        case .ticket: return Color(red: 0.220, green: 0.741, blue: 0.973)    // sky blue
        case .souvenir: return Color(red: 0.961, green: 0.620, blue: 0.043)  // gold
        case .transport: return Color(red: 0.078, green: 0.722, blue: 0.651) // teal
        case .hotel: return accent                                            // lavender
        case .other: return Color(red: 0.506, green: 0.549, blue: 0.973)     // periwinkle
        }
    }

    static func categoryIcon(for category: ExpenseCategory) -> String {
        switch category {
        case .food: return "fork.knife"
        case .ticket: return "ticket"
        case .souvenir: return "gift"
        case .transport: return "bus"
        case .hotel: return "bed.double"
        case .other: return "star"
        }
    }
}

// MARK: - Rounded display fonts

extension Font {
    static var parkHeadline: Font { .system(.headline, design: .rounded, weight: .semibold) }
    static var parkTitle: Font { .system(.title2, design: .rounded, weight: .bold) }

    static func parkBigNumber(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
}

// MARK: - Tab backgrounds

extension View {
    /// Pastel sky + drifting stars/clouds behind a plain (non-List) screen.
    func parkBackground() -> some View {
        background {
            ZStack {
                ParkTheme.parkSkyGradient.ignoresSafeArea()
                ParkAmbience()
            }
        }
    }

    /// Full tab treatment for a List-based tab root: pastel sky + drifting
    /// stars/clouds behind the list, translucent navigation bar.
    func parkTab() -> some View {
        scrollContentBackground(.hidden)
            .toolbarBackground(ParkTheme.skyTop.opacity(0.55), for: .navigationBar)
            .background {
                ZStack {
                    ParkTheme.parkSkyGradient.ignoresSafeArea()
                    ParkAmbience()
                }
            }
    }

    /// Translucent white row over the pastel sky.
    func parkRowBackground() -> some View {
        listRowBackground(Color.white.opacity(0.5))
    }

    /// Clear row (for glass-card / ticket sections).
    func parkClearRowBackground() -> some View {
        listRowBackground(Color.clear)
    }
}

// MARK: - Springy press button

/// Main action button: lavender capsule, scales to 0.96 with a spring
/// while pressed. Use for primary actions only (destructive buttons keep
/// their own style).
struct ParkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(ParkTheme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(ParkTheme.accent.opacity(0.22), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Land section header

/// Land section header: land-color dot + rounded bold title.
struct ParkLandHeader: View {
    let land: String

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(ParkTheme.landColor(for: land))
                .frame(width: 9, height: 9)
            Text(land)
                .font(.parkHeadline)
                .foregroundStyle(ParkTheme.ink)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Progress ring + pulsing dot

/// Small progress ring (e.g. live queue minutes vs 120) in a land color.
struct ParkProgressRing: View {
    var progress: Double  // 0...1
    var color: Color
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: 4)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }
}

/// Gentle breathing dot (live / active states).
struct PulsingDot: View {
    var color: Color
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .scaleEffect(pulse ? 1.5 : 1)
            .opacity(pulse ? 0.55 : 1)
            .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
            .onAppear { pulse = true }
    }
}
