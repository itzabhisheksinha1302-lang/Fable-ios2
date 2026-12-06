import SwiftUI

/// Custom vector reproduction of the user's metallic two-blade FABLE 'F' logo
/// (file_00000000998c8208966e007a541a278e.png).
struct FableMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        // Upper sweeping wing
        path.move(to: CGPoint(x: w * 0.14, y: h * 0.44))
        path.addCurve(
            to: CGPoint(x: w * 0.46, y: h * 0.10),
            control1: CGPoint(x: w * 0.16, y: h * 0.24),
            control2: CGPoint(x: w * 0.28, y: h * 0.10)
        )
        path.addLine(to: CGPoint(x: w * 0.94, y: h * 0.10))
        path.addCurve(
            to: CGPoint(x: w * 0.62, y: h * 0.34),
            control1: CGPoint(x: w * 0.90, y: h * 0.26),
            control2: CGPoint(x: w * 0.78, y: h * 0.34)
        )
        path.addLine(to: CGPoint(x: w * 0.34, y: h * 0.34))
        path.addCurve(
            to: CGPoint(x: w * 0.14, y: h * 0.44),
            control1: CGPoint(x: w * 0.24, y: h * 0.34),
            control2: CGPoint(x: w * 0.18, y: h * 0.38)
        )
        path.closeSubpath()

        // Lower sweeping blade
        path.move(to: CGPoint(x: w * 0.08, y: h * 0.90))
        path.addCurve(
            to: CGPoint(x: w * 0.36, y: h * 0.44),
            control1: CGPoint(x: w * 0.12, y: h * 0.62),
            control2: CGPoint(x: w * 0.20, y: h * 0.44)
        )
        path.addLine(to: CGPoint(x: w * 0.72, y: h * 0.44))
        path.addCurve(
            to: CGPoint(x: w * 0.46, y: h * 0.66),
            control1: CGPoint(x: w * 0.70, y: h * 0.58),
            control2: CGPoint(x: w * 0.60, y: h * 0.66)
        )
        path.addLine(to: CGPoint(x: w * 0.34, y: h * 0.66))
        path.addCurve(
            to: CGPoint(x: w * 0.08, y: h * 0.90),
            control1: CGPoint(x: w * 0.22, y: h * 0.66),
            control2: CGPoint(x: w * 0.14, y: h * 0.78)
        )
        path.closeSubpath()

        return path
    }
}

struct FableMark: View {
    @Environment(\.colorScheme) private var colorScheme
    var monochrome: Bool = false

    var body: some View {
        if monochrome {
            FableMarkShape()
                .fill(Color.primary)
        } else {
            FableMarkShape()
                .fill(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white, Color(white: 0.72), Color(white: 0.48), Color(white: 0.85)]
                            : [Color(white: 0.15), Color(white: 0.38), Color(white: 0.18), Color(white: 0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
        }
    }
}

/// Custom 2-line hamburger icon guaranteed to render crisply on iOS 15.
struct FableMenuIcon: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Capsule()
                .fill(Color.primary)
                .frame(width: 17, height: 2)
            Capsule()
                .fill(Color.primary)
                .frame(width: 11, height: 2)
        }
        .accessibilityHidden(true)
    }
}

/// Animated Fable logo with orbiting dots for real request lifecycle states.
struct FableActivityMark: View {
    let isActive: Bool
    @State private var rotation: Double = 0

    var body: some View {
        ZStack {
            FableMark(monochrome: true)
                .frame(width: 17, height: 17)

            if isActive {
                ZStack {
                    Circle().fill(Color.primary.opacity(0.85)).frame(width: 3.5, height: 3.5).offset(y: -12)
                    Circle().fill(Color.primary.opacity(0.55)).frame(width: 2.8, height: 2.8).offset(x: 10, y: -5)
                    Circle().fill(Color.primary.opacity(0.35)).frame(width: 2.2, height: 2.2).offset(x: 11, y: 5)
                }
                .rotationEffect(.degrees(rotation))
                .onAppear {
                    withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) {
                        rotation = 360
                    }
                }
                .onDisappear {
                    rotation = 0
                }
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}
