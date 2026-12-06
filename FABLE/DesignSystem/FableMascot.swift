import SwiftUI

enum MascotMood {
    case idle
    case thinking
    case listening
}

/// Expressive Liquid Glass FABLE companion mascot inspired by ChatGPT's breathing orb,
/// Duolingo Duo's expressiveness, and Grok's companion aura.
struct FableMascotView: View {
    let mood: MascotMood
    @State private var breathe = false
    @State private var blink = false

    var body: some View {
        ZStack {
            // Soft outer aura
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (mood == .listening ? Color.red : FablePalette.blue).opacity(mood == .idle ? 0.20 : 0.36),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: 54
                    )
                )
                .frame(width: 108, height: 108)
                .scaleEffect(breathe ? 1.10 : 0.94)

            // Liquid Glass companion sphere
            ZStack {
                FableMark()
                    .frame(width: 44, height: 44)
                    .offset(y: breathe ? -2 : 2)

                // Expressive subtle twin glint eyes on the upper blade
                HStack(spacing: 5) {
                    Capsule()
                        .fill(Color.white.opacity(0.92))
                        .frame(width: 4, height: blink ? 1.5 : 5)
                    Capsule()
                        .fill(Color.white.opacity(0.92))
                        .frame(width: 4, height: blink ? 1.5 : 5)
                }
                .offset(x: 3, y: -9)
            }
            .frame(width: 78, height: 78)
            .fableGlassCircle(tint: mood == .listening ? .red : FablePalette.blue)
            .scaleEffect(breathe ? 1.04 : 0.98)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: mood == .idle ? 2.2 : 0.9).repeatForever(autoreverses: true)) {
                breathe = true
            }
            Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { _ in
                withAnimation(.easeInOut(duration: 0.12)) { blink = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    withAnimation(.easeInOut(duration: 0.12)) { blink = false }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
