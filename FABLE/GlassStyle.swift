import SwiftUI

private enum FablePalette {
    static let blue = Color(red: 0.20, green: 0.52, blue: 1.00)
    static let blueSoft = Color(red: 0.32, green: 0.63, blue: 1.00)
}

struct GlassPanel: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.48), Color.white.opacity(0.10), Color.primary.opacity(0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
            )
            .shadow(color: .black.opacity(0.055), radius: 18, x: 0, y: 8)
    }
}

extension View {
    func fableGlass(radius: CGFloat = 22) -> some View { modifier(GlassPanel(radius: radius)) }
}

struct FablePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.955 : 1)
            .shadow(color: FablePalette.blue.opacity(configuration.isPressed ? 0.30 : 0.13),
                    radius: configuration.isPressed ? 13 : 7, x: 0, y: 0)
            .animation(.spring(response: 0.30, dampingFraction: 0.66), value: configuration.isPressed)
    }
}

struct FablePrimaryButton: ViewModifier {
    var radius: CGFloat = 15
    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(colors: [FablePalette.blueSoft, FablePalette.blue],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color.white.opacity(0.35), lineWidth: 0.8)
            )
            .shadow(color: FablePalette.blue.opacity(0.32), radius: 12, x: 0, y: 3)
    }
}

extension View {
    func fablePrimaryButton(radius: CGFloat = 15) -> some View {
        modifier(FablePrimaryButton(radius: radius))
    }
}
