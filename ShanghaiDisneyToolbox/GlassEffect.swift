import SwiftUI

/// Liquid glass card, iOS 17-safe.
///
/// On iOS 26+ (including the iOS 27 SDK build) this applies a real
/// `.glassEffect`; on older iOS it falls back to a system material
/// background. The `.glassEffect` call lives only inside the
/// `if #available(iOS 26.0, *)` branch, so the file still compiles with
/// deployment target iOS 17.0.
extension View {
    @ViewBuilder
    func liquidGlassCard() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
        } else {
            self.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        }
    }
}
