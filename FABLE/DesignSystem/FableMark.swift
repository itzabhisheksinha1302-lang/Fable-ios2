import SwiftUI

/// Fable brand mark using the exact winking plush cloud/star mascot (`fable_logo_mascot`),
/// replacing the previous `F` monogram across Splash, Onboarding, Sidebar, Chat, and Mascot views.
struct FableMark: View {
    var monochrome: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image("fable_logo_mascot")
            .resizable()
            .scaledToFit()
            .shadow(
                color: monochrome
                    ? .clear
                    : (colorScheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.14)),
                radius: 4, x: 0, y: 2
            )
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

/// Animated Fable mascot logo with Duo-style expressive bounce, tilt, and orbiting sparkles when active.
struct FableActivityMark: View {
    let isActive: Bool
    @State private var rotation: Double = 0
    @State private var bounce: Bool = false

    var body: some View {
        ZStack {
            FableMark(monochrome: true)
                .frame(width: 22, height: 22)
                .offset(y: isActive && bounce ? -3 : 0)
                .rotationEffect(.degrees(isActive && bounce ? 7 : (isActive ? -7 : 0)))
                .scaleEffect(isActive && bounce ? 1.08 : 0.96)

            if isActive {
                ZStack {
                    Circle().fill(Color.primary.opacity(0.85)).frame(width: 3.5, height: 3.5).offset(y: -14)
                    Circle().fill(Color.primary.opacity(0.55)).frame(width: 2.8, height: 2.8).offset(x: 12, y: -6)
                    Circle().fill(Color.primary.opacity(0.35)).frame(width: 2.2, height: 2.2).offset(x: 12, y: 6)
                }
                .rotationEffect(.degrees(rotation))
                .onAppear {
                    withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) {
                        rotation = 360
                    }
                    withAnimation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true)) {
                        bounce = true
                    }
                }
                .onDisappear {
                    rotation = 0
                    bounce = false
                }
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}

/// Exact 3-node connected share glyph matching Screenshot_20261206-134806.jpg.
struct FableShareNodesIcon: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let left = CGPoint(x: w * 0.22, y: h * 0.50)
            let topRight = CGPoint(x: w * 0.78, y: h * 0.20)
            let bottomRight = CGPoint(x: w * 0.78, y: h * 0.80)
            let r = w * 0.13

            var lines = Path()
            lines.move(to: left)
            lines.addLine(to: topRight)
            lines.move(to: left)
            lines.addLine(to: bottomRight)
            context.stroke(lines, with: .foreground, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

            for pt in [left, topRight, bottomRight] {
                let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.clear))
                context.stroke(Path(ellipseIn: rect), with: .foreground, lineWidth: 1.5)
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}
