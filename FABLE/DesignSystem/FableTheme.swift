import SwiftUI

enum FablePalette {
    static let blue = Color(red: 0.16, green: 0.49, blue: 1.00)
    static let blueSoft = Color(red: 0.34, green: 0.64, blue: 1.00)
    static let glassHighlight = Color.white.opacity(0.62)
    static let glassEdge = Color.white.opacity(0.18)
    static let glassShadow = Color.black.opacity(0.08)
    static let ambientTop = Color(red: 0.90, green: 0.94, blue: 1.00)
    static let ambientBottom = Color(red: 0.96, green: 0.97, blue: 0.99)
    static let ambientDarkTop = Color(red: 0.08, green: 0.10, blue: 0.15)
    static let ambientDarkBottom = Color(red: 0.05, green: 0.06, blue: 0.09)
}

/// Lightweight ambient backdrop inspired by iOS Liquid Glass references,
/// tuned to avoid expensive blur/shader passes on iPhone 6s.
struct FableAmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [FablePalette.ambientDarkTop, FablePalette.ambientDarkBottom]
                : [FablePalette.ambientTop, Color(uiColor: .systemBackground), FablePalette.ambientBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

/// iOS 15-compatible Liquid Glass surface modifier with specular rim highlight
/// and Reduce Transparency fallback for accessibility & older hardware.
struct LiquidGlassModifier: ViewModifier {
    var radius: CGFloat = 22
    var tint: Color = .clear
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                if reduceTransparency {
                    shape.fill(Color(uiColor: .secondarySystemBackground))
                } else {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        if tint != .clear {
                            shape.fill(tint.opacity(colorScheme == .dark ? 0.16 : 0.10))
                        }
                    }
                }
            }
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.28), Color.white.opacity(0.07), Color.white.opacity(0.04)]
                            : [FablePalette.glassHighlight, FablePalette.glassEdge, Color.black.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            )
            .shadow(color: FablePalette.glassShadow, radius: 14, x: 0, y: 6)
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color = .clear
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                if reduceTransparency {
                    Capsule().fill(Color(uiColor: .secondarySystemBackground))
                } else {
                    ZStack {
                        Capsule().fill(.ultraThinMaterial)
                        if tint != .clear {
                            Capsule().fill(tint.opacity(colorScheme == .dark ? 0.18 : 0.12))
                        }
                    }
                }
            }
            .overlay(
                Capsule().stroke(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.30), Color.white.opacity(0.08)]
                            : [Color.white.opacity(0.70), Color.black.opacity(0.07)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            )
            .shadow(color: FablePalette.glassShadow, radius: 12, x: 0, y: 5)
    }
}

struct FablePrimaryPillModifier: ViewModifier {
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(
                LinearGradient(
                    colors: [FablePalette.blueSoft, FablePalette.blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: shape
            )
            .overlay(
                shape.stroke(Color.white.opacity(0.38), lineWidth: 0.9)
            )
            .shadow(color: FablePalette.blue.opacity(0.30), radius: 12, x: 0, y: 4)
    }
}

struct FablePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

extension View {
    func fableGlass(radius: CGFloat = 22, tint: Color = .clear) -> some View {
        modifier(LiquidGlassModifier(radius: radius, tint: tint))
    }

    func fableGlassCapsule(tint: Color = .clear) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint))
    }

    func fablePrimaryPill(radius: CGFloat = 24) -> some View {
        modifier(FablePrimaryPillModifier(radius: radius))
    }
}
