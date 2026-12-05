import SwiftUI

/// Custom vector reproduction of the hand-drawn FABLE double-petal / plume mark.
struct FableMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        // Upper sweeping plume forming the top bar of the 'F'
        path.move(to: CGPoint(x: w * 0.20, y: h * 0.88))
        path.addCurve(
            to: CGPoint(x: w * 0.44, y: h * 0.14),
            control1: CGPoint(x: w * 0.14, y: h * 0.52),
            control2: CGPoint(x: w * 0.20, y: h * 0.20)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.86, y: h * 0.20),
            control1: CGPoint(x: w * 0.62, y: h * 0.08),
            control2: CGPoint(x: w * 0.86, y: h * 0.10)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.44, y: h * 0.42),
            control1: CGPoint(x: w * 0.86, y: h * 0.34),
            control2: CGPoint(x: w * 0.62, y: h * 0.38)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.20, y: h * 0.88),
            control1: CGPoint(x: w * 0.32, y: h * 0.46),
            control2: CGPoint(x: w * 0.26, y: h * 0.68)
        )
        path.closeSubpath()

        // Lower inner petal forming the middle stroke of the 'F'
        path.move(to: CGPoint(x: w * 0.36, y: h * 0.86))
        path.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.52),
            control1: CGPoint(x: w * 0.40, y: h * 0.60),
            control2: CGPoint(x: w * 0.56, y: h * 0.48)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.54, y: h * 0.76),
            control1: CGPoint(x: w * 0.78, y: h * 0.64),
            control2: CGPoint(x: w * 0.66, y: h * 0.74)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.36, y: h * 0.86),
            control1: CGPoint(x: w * 0.44, y: h * 0.78),
            control2: CGPoint(x: w * 0.39, y: h * 0.82)
        )
        path.closeSubpath()

        return path
    }
}

struct FableMark: View {
    var strokeOnly: Bool = true
    var lineWidth: CGFloat = 2.0

    var body: some View {
        if strokeOnly {
            FableMarkShape()
                .stroke(Color.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        } else {
            FableMarkShape()
                .fill(Color.primary)
        }
    }
}

/// Animated Fable logo with orbiting dots matching the hand-drawn
/// "Working...", "Fabricating...", "Implementing...", "Articulating..." indicator.
/// Only animates when `isActive` is true (never fakes activity).
struct FableActivityMark: View {
    let isActive: Bool
    @State private var rotation: Double = 0

    var body: some View {
        ZStack {
            FableMark(strokeOnly: true, lineWidth: 1.6)
                .frame(width: 18, height: 18)

            if isActive {
                ZStack {
                    Circle().fill(Color.primary.opacity(0.85)).frame(width: 3.5, height: 3.5).offset(y: -13)
                    Circle().fill(Color.primary.opacity(0.55)).frame(width: 2.8, height: 2.8).offset(x: 11, y: -6)
                    Circle().fill(Color.primary.opacity(0.35)).frame(width: 2.2, height: 2.2).offset(x: 12, y: 5)
                }
                .rotationEffect(.degrees(rotation))
                .onAppear {
                    withAnimation(.linear(duration: 1.8).repeatForever(autoreverses: false)) {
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
