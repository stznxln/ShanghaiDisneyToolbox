import SwiftUI

/// Theme picker — lives in the 行程 tab, next to the archive-folder
/// section. Each theme is a row with a mini sky-gradient preview, its
/// name + one-line description, and a checkmark on the active one.
/// Tapping applies the theme immediately (no restart) and persists it.
struct ThemePickerView: View {
    @ObservedObject private var themeManager = ThemeManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(ParkThemeStyle.allCases, id: \.self) { style in
                Button {
                    themeManager.current = style
                } label: {
                    HStack(spacing: 12) {
                        // Mini preview: that theme's own sky gradient.
                        RoundedRectangle(cornerRadius: 10)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        style.palette.skyTop,
                                        style.palette.skyMid,
                                        style.palette.skyBottom,
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 56, height: 38)
                            .overlay {
                                SparkleShape()
                                    .fill(Color.white.opacity(0.9))
                                    .frame(width: 12, height: 12)
                            }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(style.displayName)
                                .font(.headline)
                                .foregroundStyle(ParkTheme.textPrimary)
                            Text(style.description)
                                .font(.caption)
                                .foregroundStyle(ParkTheme.textSecondary)
                        }
                        Spacer()
                        if themeManager.current == style {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ParkTheme.accent)
                        }
                    }
                    .padding(10)
                    .background(ParkTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
