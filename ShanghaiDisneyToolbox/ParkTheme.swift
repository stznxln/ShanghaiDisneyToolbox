import SwiftUI

/// Theme system — three switchable looks. Visual only: no data, no logic.
///
/// - 梦幻童话 (fairytale): the original pastel theme, default. Its palette
///   is byte-identical to the v1 theme (same RGB values).
/// - 烟花之夜 (fireworks): deep indigo night sky, gold stars, fireworks.
/// - 活力乐园 (vibrant): bright daytime sky, saturated colors, confetti.
///
/// The active theme lives in ThemeManager (persisted in UserDefaults);
/// every ParkTheme accessor below reads it, so views re-render with the
/// new look as soon as it changes (tab roots observe the manager).

// MARK: - Theme style

enum ParkThemeStyle: String, CaseIterable, Codable {
    case fairytale
    case fireworks
    case vibrant

    var displayName: String {
        switch self {
        case .fairytale: return "梦幻童话"
        case .fireworks: return "烟花之夜"
        case .vibrant: return "活力乐园"
        }
    }

    var description: String {
        switch self {
        case .fairytale: return "淡紫粉薄荷的柔和天空，城堡与星星"
        case .fireworks: return "深蓝夜空，烟花与金色星光"
        case .vibrant: return "明亮蓝天与阳光，鲜艳又热闹"
        }
    }

    var palette: ParkPalette {
        switch self {
        case .fairytale: return .fairytale
        case .fireworks: return .fireworks
        case .vibrant: return .vibrant
        }
    }
}

// MARK: - Palette

/// One theme's full set of colors. `landTints` / `landColors` are keyed
/// by land name ("探险岛", "宝藏湾", "梦幻世界", "明日世界",
/// "迪士尼·皮克斯玩具总动员", "奇想花园"); `categoryColors` by
/// ExpenseCategory. `isDark` drives the app's preferred color scheme.
struct ParkPalette {
    let skyTop: Color
    let skyMid: Color
    let skyBottom: Color
    let accent: Color
    let accentText: Color
    let rose: Color
    let mint: Color
    let gold: Color
    let sky: Color
    let textPrimary: Color
    let textSecondary: Color
    let cardBackground: Color
    let navBarTint: Color
    let tabBarTint: Color
    let buttonFill: Color
    let buttonText: Color
    let ticketTop: Color
    let ticketBottom: Color
    let castleColor: Color
    let castleOpacity: Double
    let isDark: Bool
    let landTints: [String: Color]
    let landColors: [String: Color]
    let categoryColors: [ExpenseCategory: Color]
}

extension ParkPalette {
    /// 梦幻童话 — the original palette, exact v1 values.
    static let fairytale = ParkPalette(
        skyTop: Color(red: 0.914, green: 0.894, blue: 1.0),       // #E9E4FF
        skyMid: Color(red: 0.992, green: 0.910, blue: 0.953),     // #FDE8F3
        skyBottom: Color(red: 0.914, green: 0.984, blue: 0.949),  // #E9FBF2
        accent: Color(red: 0.655, green: 0.545, blue: 0.980),     // #A78BFA
        accentText: Color(red: 0.231, green: 0.184, blue: 0.290), // #3B2F4A
        rose: Color(red: 0.976, green: 0.659, blue: 0.831),       // #F9A8D4
        mint: Color(red: 0.431, green: 0.906, blue: 0.718),       // #6EE7B7
        gold: Color(red: 0.988, green: 0.827, blue: 0.302),       // #FCD34D
        sky: Color(red: 0.576, green: 0.773, blue: 0.992),        // #93C5FD
        textPrimary: Color(red: 0.231, green: 0.184, blue: 0.290), // #3B2F4A
        textSecondary: Color(red: 0.231, green: 0.184, blue: 0.290).opacity(0.62),
        cardBackground: Color.white.opacity(0.5),
        navBarTint: Color(red: 0.914, green: 0.894, blue: 1.0).opacity(0.55),
        tabBarTint: Color.white.opacity(0.65),
        buttonFill: Color(red: 0.655, green: 0.545, blue: 0.980).opacity(0.22),
        buttonText: Color(red: 0.231, green: 0.184, blue: 0.290),
        ticketTop: Color(red: 0.914, green: 0.894, blue: 1.0),    // #E9E4FF
        ticketBottom: Color(red: 0.992, green: 0.910, blue: 0.953), // #FDE8F3
        castleColor: Color(red: 0.655, green: 0.545, blue: 0.980), // #A78BFA
        castleOpacity: 0.30,
        isDark: false,
        landTints: [
            "探险岛": Color(red: 0.820, green: 0.980, blue: 0.898),
            "宝藏湾": Color(red: 0.800, green: 0.984, blue: 0.945),
            "梦幻世界": Color(red: 0.988, green: 0.906, blue: 0.953),
            "明日世界": Color(red: 0.878, green: 0.949, blue: 1.0),
            "迪士尼·皮克斯玩具总动员": Color(red: 0.878, green: 0.906, blue: 1.0),
            "奇想花园": Color(red: 0.929, green: 0.914, blue: 0.996),
        ],
        landColors: [
            "探险岛": Color(red: 0.063, green: 0.725, blue: 0.506),
            "宝藏湾": Color(red: 0.078, green: 0.722, blue: 0.651),
            "梦幻世界": Color(red: 0.925, green: 0.286, blue: 0.600),
            "明日世界": Color(red: 0.220, green: 0.741, blue: 0.973),
            "迪士尼·皮克斯玩具总动员": Color(red: 0.506, green: 0.549, blue: 0.973),
            "奇想花园": Color(red: 0.655, green: 0.545, blue: 0.980),
        ],
        categoryColors: [
            .food: Color(red: 0.925, green: 0.286, blue: 0.600),
            .ticket: Color(red: 0.220, green: 0.741, blue: 0.973),
            .souvenir: Color(red: 0.961, green: 0.620, blue: 0.043),
            .transport: Color(red: 0.078, green: 0.722, blue: 0.651),
            .hotel: Color(red: 0.655, green: 0.545, blue: 0.980),
            .other: Color(red: 0.506, green: 0.549, blue: 0.973),
        ]
    )

    /// 烟花之夜 — deep indigo night, gold fireworks accent, light text.
    static let fireworks = ParkPalette(
        skyTop: Color(red: 0.118, green: 0.106, blue: 0.294),      // #1E1B4B
        skyMid: Color(red: 0.298, green: 0.114, blue: 0.584),      // #4C1D95
        skyBottom: Color(red: 0.616, green: 0.090, blue: 0.302),   // #9D174D
        accent: Color(red: 0.988, green: 0.827, blue: 0.302),      // #FCD34D gold
        accentText: Color(red: 0.231, green: 0.184, blue: 0.290),  // #3B2F4A on gold
        rose: Color(red: 0.957, green: 0.447, blue: 0.714),        // #F472B6
        mint: Color(red: 0.204, green: 0.827, blue: 0.600),        // #34D399
        gold: Color(red: 0.988, green: 0.827, blue: 0.302),        // #FCD34D
        sky: Color(red: 0.220, green: 0.741, blue: 0.973),         // #38BDF8
        textPrimary: Color(red: 0.961, green: 0.953, blue: 1.0),   // #F5F3FF
        textSecondary: Color(red: 0.769, green: 0.710, blue: 0.992), // #C4B5FD
        cardBackground: Color.white.opacity(0.10),
        navBarTint: Color(red: 0.118, green: 0.106, blue: 0.294).opacity(0.75),
        tabBarTint: Color(red: 0.118, green: 0.106, blue: 0.294).opacity(0.75),
        buttonFill: Color(red: 0.988, green: 0.827, blue: 0.302),  // solid gold
        buttonText: Color(red: 0.231, green: 0.184, blue: 0.290),  // #3B2F4A on gold
        ticketTop: Color(red: 0.298, green: 0.114, blue: 0.584),   // #4C1D95
        ticketBottom: Color(red: 0.494, green: 0.133, blue: 0.808), // #7E22CE
        castleColor: Color(red: 0.769, green: 0.710, blue: 0.992), // #C4B5FD
        castleOpacity: 0.45,
        isDark: true,
        landTints: [
            "探险岛": Color(red: 0.204, green: 0.827, blue: 0.600).opacity(0.30),
            "宝藏湾": Color(red: 0.180, green: 0.831, blue: 0.749).opacity(0.30),
            "梦幻世界": Color(red: 0.957, green: 0.447, blue: 0.714).opacity(0.30),
            "明日世界": Color(red: 0.220, green: 0.741, blue: 0.973).opacity(0.30),
            "迪士尼·皮克斯玩具总动员": Color(red: 0.506, green: 0.549, blue: 0.973).opacity(0.30),
            "奇想花园": Color(red: 0.655, green: 0.545, blue: 0.980).opacity(0.30),
        ],
        landColors: [
            "探险岛": Color(red: 0.204, green: 0.827, blue: 0.600),  // #34D399
            "宝藏湾": Color(red: 0.180, green: 0.831, blue: 0.749),  // #2DD4BF
            "梦幻世界": Color(red: 0.957, green: 0.447, blue: 0.714), // #F472B6
            "明日世界": Color(red: 0.220, green: 0.741, blue: 0.973), // #38BDF8
            "迪士尼·皮克斯玩具总动员": Color(red: 0.506, green: 0.549, blue: 0.973), // #818CF8
            "奇想花园": Color(red: 0.769, green: 0.710, blue: 0.992), // #C4B5FD
        ],
        categoryColors: [
            .food: Color(red: 0.957, green: 0.447, blue: 0.714),
            .ticket: Color(red: 0.220, green: 0.741, blue: 0.973),
            .souvenir: Color(red: 0.984, green: 0.749, blue: 0.141),
            .transport: Color(red: 0.180, green: 0.831, blue: 0.749),
            .hotel: Color(red: 0.769, green: 0.710, blue: 0.992),
            .other: Color(red: 0.506, green: 0.549, blue: 0.973),
        ]
    )

    /// 活力乐园 — bright daytime sky, saturated coral accent, dark text.
    static let vibrant = ParkPalette(
        skyTop: Color(red: 0.220, green: 0.741, blue: 0.973),      // #38BDF8
        skyMid: Color(red: 0.992, green: 0.906, blue: 0.541),      // #FDE68A
        skyBottom: Color(red: 1.0, green: 0.973, blue: 0.906),     // #FFF8E7
        accent: Color(red: 0.957, green: 0.247, blue: 0.369),      // #F43F5E coral
        accentText: Color.white,
        rose: Color(red: 0.984, green: 0.443, blue: 0.522),        // #FB7185
        mint: Color(red: 0.063, green: 0.725, blue: 0.506),        // #10B981
        gold: Color(red: 0.961, green: 0.620, blue: 0.043),        // #F59E0B
        sky: Color(red: 0.055, green: 0.647, blue: 0.914),         // #0EA5E9
        textPrimary: Color(red: 0.231, green: 0.184, blue: 0.290), // #3B2F4A
        textSecondary: Color(red: 0.231, green: 0.184, blue: 0.290).opacity(0.62),
        cardBackground: Color.white.opacity(0.55),
        navBarTint: Color(red: 0.220, green: 0.741, blue: 0.973).opacity(0.45),
        tabBarTint: Color.white.opacity(0.65),
        buttonFill: Color(red: 0.957, green: 0.247, blue: 0.369).opacity(0.22),
        buttonText: Color(red: 0.231, green: 0.184, blue: 0.290),
        ticketTop: Color(red: 0.220, green: 0.741, blue: 0.973),   // #38BDF8
        ticketBottom: Color(red: 0.992, green: 0.906, blue: 0.541), // #FDE68A
        castleColor: Color(red: 0.576, green: 0.773, blue: 0.992), // #93C5FD
        castleOpacity: 0.35,
        isDark: false,
        landTints: [
            "探险岛": Color(red: 0.655, green: 0.953, blue: 0.816),
            "宝藏湾": Color(red: 0.600, green: 0.965, blue: 0.895),
            "梦幻世界": Color(red: 0.984, green: 0.808, blue: 0.910),
            "明日世界": Color(red: 0.729, green: 0.902, blue: 0.992),
            "迪士尼·皮克斯玩具总动员": Color(red: 0.780, green: 0.824, blue: 0.996),
            "奇想花园": Color(red: 0.867, green: 0.839, blue: 0.996),
        ],
        landColors: [
            "探险岛": Color(red: 0.024, green: 0.588, blue: 0.412),  // #059669
            "宝藏湾": Color(red: 0.051, green: 0.580, blue: 0.533),  // #0D9488
            "梦幻世界": Color(red: 0.882, green: 0.114, blue: 0.282), // #E11D48
            "明日世界": Color(red: 0.008, green: 0.518, blue: 0.780), // #0284C7
            "迪士尼·皮克斯玩具总动员": Color(red: 0.310, green: 0.275, blue: 0.898), // #4F46E5
            "奇想花园": Color(red: 0.486, green: 0.227, blue: 0.929), // #7C3AED
        ],
        categoryColors: [
            .food: Color(red: 0.882, green: 0.114, blue: 0.282),
            .ticket: Color(red: 0.008, green: 0.518, blue: 0.780),
            .souvenir: Color(red: 0.851, green: 0.467, blue: 0.024),
            .transport: Color(red: 0.051, green: 0.580, blue: 0.533),
            .hotel: Color(red: 0.486, green: 0.227, blue: 0.929),
            .other: Color(red: 0.310, green: 0.275, blue: 0.898),
        ]
    )
}

// MARK: - Theme manager

/// The active theme, persisted across launches. Default is 梦幻童话.
final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    private let key = "shanghaiDisneyQueue.theme"

    @Published var current: ParkThemeStyle {
        didSet { UserDefaults.standard.set(current.rawValue, forKey: key) }
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: key),
           let style = ParkThemeStyle(rawValue: raw) {
            current = style
        } else {
            current = .fairytale
        }
    }
}

// MARK: - Theme-aware accessors

/// Everything below reads the active theme, so any view that observes
/// ThemeManager (or sits under a tab root that does) re-renders with the
/// new look as soon as the theme changes — no restart needed.
enum ParkTheme {
    static var style: ParkThemeStyle { ThemeManager.shared.current }
    static var palette: ParkPalette { style.palette }

    static var skyTop: Color { palette.skyTop }
    static var skyMid: Color { palette.skyMid }
    static var skyBottom: Color { palette.skyBottom }
    static let cream = Color(red: 1.0, green: 0.973, blue: 0.906)        // #FFF8E7
    static var accent: Color { palette.accent }
    static var accentText: Color { palette.accentText }
    static var rose: Color { palette.rose }
    static var mint: Color { palette.mint }
    static var gold: Color { palette.gold }
    static var sky: Color { palette.sky }
    /// Primary text color — the old `ink`, now theme-aware (light cream
    /// on the dark fireworks theme, deep plum on the light themes).
    static var ink: Color { palette.textPrimary }
    static var textPrimary: Color { palette.textPrimary }
    static var textSecondary: Color { palette.textSecondary }
    static var cardBackground: Color { palette.cardBackground }
    static var navBarTint: Color { palette.navBarTint }
    static var tabBarTint: Color { palette.tabBarTint }
    static var castleColor: Color { palette.castleColor }
    static var castleOpacity: Double { palette.castleOpacity }
    static var isDark: Bool { palette.isDark }

    /// Sky gradient: top → middle (0.45) → bottom.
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

    /// Soft tint per land (chips, collected-row backgrounds).
    static func landTint(for land: String) -> Color {
        palette.landTints[land] ?? palette.accent
    }

    /// Deeper tone per land (dots, rings, small marks).
    static func landColor(for land: String) -> Color {
        palette.landColors[land] ?? palette.accent
    }

    /// Category color for expense icons/chips.
    static func categoryColor(for category: ExpenseCategory) -> Color {
        palette.categoryColors[category] ?? palette.accent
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
    /// Theme sky + ambience behind a plain (non-List) screen.
    func parkBackground() -> some View {
        background {
            ZStack {
                ParkTheme.parkSkyGradient.ignoresSafeArea()
                ParkAmbience()
            }
        }
    }

    /// Full tab treatment for a List-based tab root: theme sky + ambience
    /// behind the list, translucent navigation bar.
    func parkTab() -> some View {
        scrollContentBackground(.hidden)
            .toolbarBackground(ParkTheme.navBarTint, for: .navigationBar)
            .background {
                ZStack {
                    ParkTheme.parkSkyGradient.ignoresSafeArea()
                    ParkAmbience()
                }
            }
    }

    /// Translucent row over the theme sky.
    func parkRowBackground() -> some View {
        listRowBackground(ParkTheme.cardBackground)
    }

    /// Clear row (for glass-card / ticket sections).
    func parkClearRowBackground() -> some View {
        listRowBackground(Color.clear)
    }
}

// MARK: - Springy press button

/// Main action button: theme capsule, scales to 0.96 with a spring
/// while pressed. Use for primary actions only (destructive buttons keep
/// their own style).
struct ParkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(ParkTheme.palette.buttonText)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(ParkTheme.palette.buttonFill, in: Capsule())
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
