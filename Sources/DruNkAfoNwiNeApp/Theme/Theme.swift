import SwiftUI

enum Theme {
    // Deep slate palette inspired by the DruNkAfoNwiNe specification.
    static let canvasTop = Color(red: 0.043, green: 0.071, blue: 0.125)      // #0B1220
    static let canvasBottom = Color(red: 0.067, green: 0.098, blue: 0.165)   // #11192A
    static let cardSurface = Color(red: 0.102, green: 0.145, blue: 0.227)    // #1A253A
    static let cardBorder = Color.white.opacity(0.09)

    static let accentCyan = Color(red: 0.220, green: 0.741, blue: 0.973)     // #38BDF8
    static let accentBlue = Color(red: 0.376, green: 0.647, blue: 0.980)     // #60A5FA
    static let accentMint = Color(red: 0.204, green: 0.827, blue: 0.600)     // #34D399
    static let accentAmber = Color(red: 0.984, green: 0.749, blue: 0.141)    // #FBBF24
    static let accentCoral = Color(red: 0.973, green: 0.443, blue: 0.443)    // #F87171

    static let backgroundGradient = LinearGradient(
        colors: [canvasTop, canvasBottom],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let accentGradient = LinearGradient(
        colors: [accentCyan, accentBlue],
        startPoint: .leading,
        endPoint: .trailing
    )
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var opacity: Double = 0.68

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.cardSurface.opacity(opacity))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Theme.cardBorder, lineWidth: 1)
                    )
            )
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 16, opacity: Double = 0.68) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, opacity: opacity))
    }
}
