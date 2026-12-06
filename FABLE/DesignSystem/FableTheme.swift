import SwiftUI

enum FablePalette {
    static let blue = Color(red: 0.00, green: 0.48, blue: 1.00)       // #007AFF
    static let blueDark = Color(red: 0.04, green: 0.52, blue: 1.00)   // #0A84FF
}

enum FableMotion {
    static let bouncy = Animation.spring(response: 0.34, dampingFraction: 0.70)
    static let snappyBouncy = Animation.spring(response: 0.25, dampingFraction: 0.65)
    static let sheetBouncy = Animation.spring(response: 0.38, dampingFraction: 0.76)
}

/// Fast, zero-overdraw background matching DeepSeek on iOS 15:
/// Pure #000000 / deep charcoal in Dark Mode and crisp #FFFFFF in Light Mode.
struct FableAmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        (colorScheme == .dark ? Color.black : Color.white)
            .ignoresSafeArea()
    }
}

/// iPhone 6s-optimized Liquid Glass surface (zero offscreen shadow passes):
/// Single translucent material/fill layer + crisp directional hairline rim.
struct LiquidGlassSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color = .clear
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                if reduceTransparency {
                    shape.fill(colorScheme == .dark ? Color(white: 0.14) : Color(white: 0.95))
                } else {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(
                            colorScheme == .dark
                                ? Color(white: 0.15).opacity(0.45)
                                : Color(white: 0.96).opacity(0.55)
                        )
                        if tint != .clear {
                            shape.fill(tint.opacity(colorScheme == .dark ? 0.16 : 0.08))
                        }
                    }
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.28), Color.white.opacity(0.08), Color.white.opacity(0.16)]
                            : [Color.white.opacity(0.90), Color.black.opacity(0.07), Color.black.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
            )
    }
}

struct FablePrimaryPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let base = colorScheme == .dark ? FablePalette.blueDark : FablePalette.blue
        content.background(base, in: Capsule())
    }
}

struct FablePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(FableMotion.snappyBouncy, value: configuration.isPressed)
    }
}

extension View {
    func fableGlass(radius: CGFloat = 26, tint: Color = .clear) -> some View {
        modifier(LiquidGlassSurfaceModifier(shape: RoundedRectangle(cornerRadius: radius, style: .continuous), tint: tint))
    }

    func fableGlassCapsule(tint: Color = .clear) -> some View {
        modifier(LiquidGlassSurfaceModifier(shape: Capsule(), tint: tint))
    }

    func fableGlassCircle(tint: Color = .clear) -> some View {
        modifier(LiquidGlassSurfaceModifier(shape: Circle(), tint: tint))
    }

    func fablePrimaryPill() -> some View {
        modifier(FablePrimaryPillModifier())
    }
}
