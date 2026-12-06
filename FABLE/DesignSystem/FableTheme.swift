import SwiftUI

enum FablePalette {
    static let blue = Color(red: 0.00, green: 0.48, blue: 1.00)       // Apple iOS #007AFF
    static let blueDark = Color(red: 0.04, green: 0.52, blue: 1.00)   // Apple iOS #0A84FF
    static let glassShadowLight = Color.black.opacity(0.09)
    static let glassShadowDark = Color.black.opacity(0.65)
}

enum FableMotion {
    static let bouncy = Animation.spring(response: 0.36, dampingFraction: 0.68, blendDuration: 0.1)
    static let snappyBouncy = Animation.spring(response: 0.28, dampingFraction: 0.62)
    static let sheetBouncy = Animation.spring(response: 0.42, dampingFraction: 0.74)
}

struct FableAmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                Color.black

                RadialGradient(
                    colors: [
                        Color(red: 0.08, green: 0.24, blue: 0.56).opacity(0.28),
                        Color.black.opacity(0.0)
                    ],
                    center: UnitPoint(x: 0.5, y: 0.36),
                    startRadius: 10,
                    endRadius: 230
                )

                LinearGradient(
                    colors: [
                        Color.clear,
                        Color.clear,
                        Color(red: 0.07, green: 0.22, blue: 0.52).opacity(0.38),
                        Color(red: 0.14, green: 0.40, blue: 0.85).opacity(0.48)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.95, green: 0.96, blue: 0.99),
                        Color(red: 0.98, green: 0.98, blue: 1.00),
                        Color(red: 0.93, green: 0.95, blue: 0.99)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct LiquidGlassSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color = .clear
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                if reduceTransparency {
                    shape.fill(colorScheme == .dark ? Color(white: 0.11) : Color.white)
                } else {
                    ZStack {
                        shape.fill(.ultraThinMaterial)

                        shape.fill(
                            LinearGradient(
                                colors: colorScheme == .dark
                                    ? [
                                        Color(white: 0.16).opacity(0.75),
                                        Color(red: 0.40, green: 0.66, blue: 1.00).opacity(0.06),
                                        Color(white: 0.12).opacity(0.65)
                                      ]
                                    : [
                                        Color.white.opacity(0.88),
                                        Color.white.opacity(0.42),
                                        Color.white.opacity(0.70)
                                      ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                        if tint != .clear {
                            shape.fill(tint.opacity(colorScheme == .dark ? 0.18 : 0.09))
                        }
                    }
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [
                                Color.white.opacity(0.42),
                                Color.white.opacity(0.10),
                                Color(red: 0.45, green: 0.72, blue: 1.00).opacity(0.28)
                              ]
                            : [
                                Color.white.opacity(0.98),
                                Color.black.opacity(0.07),
                                Color.white.opacity(0.82)
                              ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.95
                )
            )
            .shadow(
                color: colorScheme == .dark ? FablePalette.glassShadowDark : FablePalette.glassShadowLight,
                radius: 14,
                x: 0,
                y: 5
            )
    }
}

/// Crisp Apple iOS 27 blue pill button (#007AFF light / #0A84FF dark)
/// matching Screenshot_20261206-100552.jpg & 100640.jpg.
struct FablePrimaryPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let base = colorScheme == .dark ? FablePalette.blueDark : FablePalette.blue
        content
            .background(base, in: Capsule())
            .overlay(
                Capsule().strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.18 : 0.28), lineWidth: 0.8)
            )
    }
}

struct FablePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(FableMotion.snappyBouncy, value: configuration.isPressed)
    }
}

extension View {
    func fableGlass(radius: CGFloat = 24, tint: Color = .clear) -> some View {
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
