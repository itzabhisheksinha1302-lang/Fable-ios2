import SwiftUI

/// Launch splash matching the clean horizontal lockup in Screenshot_20261206-101220.jpg:
/// Fable logo on the left + editorial "Fable" wordmark on the right, centered.
struct SplashView: View {
    var body: some View {
        ZStack {
            FableAmbientBackground()
            HStack(spacing: 12) {
                FableMark()
                    .frame(width: 42, height: 42)
                Text("Fable")
                    .font(.system(size: 38, weight: .semibold, design: .serif))
                    .foregroundColor(.primary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Fable")
        }
    }
}
