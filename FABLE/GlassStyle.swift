import SwiftUI

struct GlassPanel: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.primary.opacity(0.09), lineWidth: 1))
            .shadow(color: .black.opacity(0.045), radius: 14, x: 0, y: 6)
    }
}
extension View {
    func fableGlass(radius: CGFloat = 22) -> some View { modifier(GlassPanel(radius: radius)) }
}
struct FablePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.965 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.68), value: configuration.isPressed)
    }
}
