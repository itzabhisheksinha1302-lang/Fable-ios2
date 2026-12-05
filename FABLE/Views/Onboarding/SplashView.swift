import SwiftUI

/// Launch splash matching the hand-drawn mockup: centered FableMark + "Fable AI".
struct SplashView: View {
    var body: some View {
        ZStack {
            FableAmbientBackground()
            HStack(spacing: 14) {
                FableMark(strokeOnly: true, lineWidth: 2.3)
                    .frame(width: 44, height: 44)
                Text("Fable AI")
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Fable AI")
        }
    }
}
