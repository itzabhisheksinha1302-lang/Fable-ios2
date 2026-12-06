import SwiftUI

/// Renders each OpenAI-Dots-inspired plush character with custom SwiftUI accessories
/// and live verb animations (playing, dancing, singing, staring, crying, drawing, etc.).
struct MascotCharacterView: View {
    let mascot: FableMascotProfile
    var verb: MascotVerb = .playing
    var size: CGFloat = 76
    var animated: Bool = false

    @State private var phase: Bool = false
    @State private var blink: Bool = false

    var body: some View {
        ZStack {
            // Accessory behind body (bunny ears / antennas / cloud bumps)
            behindAccessory

            // Main squishy dot body
            bodyShape
                .fill(mascot.primaryColor)
                .frame(width: size * 0.72, height: size * 0.68)
                .overlay(
                    bodyShape
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

            // Eyes & expression
            eyesView
                .offset(y: size * 0.03)

            // Accessory in front / on top (beret, cap, glasses, sunglasses, bow)
            frontAccessory

            // Live verb props (music notes, tears, pencil, sparkles)
            if animated {
                verbOverlay
            }
        }
        .frame(width: size, height: size)
        .offset(x: animatedXOffset, y: animatedYOffset)
        .rotationEffect(.degrees(animatedRotation))
        .scaleEffect(animatedScale)
        .onAppear {
            guard animated else { return }
            withAnimation(.easeInOut(duration: verb == .dancing ? 0.35 : 0.95).repeatForever(autoreverses: true)) {
                phase = true
            }
            Timer.scheduledTimer(withTimeInterval: 3.2, repeats: true) { _ in
                withAnimation(.easeInOut(duration: 0.1)) { blink = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    withAnimation(.easeInOut(duration: 0.1)) { blink = false }
                }
            }
        }
    }

    private var animatedXOffset: CGFloat {
        guard animated else { return 0 }
        switch verb {
        case .dancing: return phase ? 7 : -7
        case .drawing: return phase ? 4 : -4
        default: return 0
        }
    }

    private var animatedYOffset: CGFloat {
        guard animated else { return 0 }
        switch verb {
        case .playing, .cheering: return phase ? -10 : 4
        case .dancing: return phase ? -6 : 2
        case .singing, .dreaming: return phase ? -5 : 3
        case .crying: return phase ? 2 : 0
        default: return 0
        }
    }

    private var animatedRotation: Double {
        guard animated else { return 0 }
        switch verb {
        case .dancing: return phase ? 8 : -8
        case .singing: return phase ? 4 : -4
        case .drawing: return phase ? -5 : 5
        default: return 0
        }
    }

    private var animatedScale: CGFloat {
        guard animated else { return 1.0 }
        switch verb {
        case .playing, .cheering: return phase ? 1.06 : 0.96
        case .staring: return phase ? 1.03 : 1.0
        default: return 1.0
        }
    }

    private var bodyShape: AnyShape {
        switch mascot.accessory {
        case .sunglasses:
            // Heart-like rounded blob
            return AnyShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
        case .glasses:
            // Rounded triangle-ish mound
            return AnyShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
        default:
            return AnyShape(Capsule())
        }
    }

    @ViewBuilder
    private var behindAccessory: some View {
        switch mascot.accessory {
        case .bunnyBow:
            HStack(spacing: size * 0.14) {
                Capsule()
                    .fill(mascot.primaryColor)
                    .frame(width: size * 0.18, height: size * 0.38)
                    .rotationEffect(.degrees(-12))
                Capsule()
                    .fill(mascot.primaryColor)
                    .frame(width: size * 0.18, height: size * 0.38)
                    .rotationEffect(.degrees(12))
            }
            .offset(y: -size * 0.28)
        case .antennas:
            HStack(spacing: size * 0.16) {
                Circle()
                    .fill(Color.white)
                    .frame(width: size * 0.18, height: size * 0.18)
                    .overlay(Circle().fill(Color.black).frame(width: size * 0.08, height: size * 0.08))
                Circle()
                    .fill(Color.white)
                    .frame(width: size * 0.18, height: size * 0.18)
                    .overlay(Circle().fill(Color.black).frame(width: size * 0.08, height: size * 0.08))
            }
            .offset(y: -size * 0.30)
        case .frogEyes:
            HStack(spacing: size * 0.12) {
                Circle()
                    .fill(Color.white)
                    .frame(width: size * 0.22, height: size * 0.22)
                    .overlay(Circle().fill(Color.black).frame(width: size * 0.10, height: size * 0.10))
                Circle()
                    .fill(Color.white)
                    .frame(width: size * 0.22, height: size * 0.22)
                    .overlay(Circle().fill(Color.black).frame(width: size * 0.10, height: size * 0.10))
            }
            .offset(y: -size * 0.26)
        case .cloud:
            HStack(spacing: -size * 0.08) {
                Circle().fill(mascot.primaryColor).frame(width: size * 0.34, height: size * 0.34)
                Circle().fill(mascot.primaryColor).frame(width: size * 0.42, height: size * 0.42).offset(y: -size * 0.06)
                Circle().fill(mascot.primaryColor).frame(width: size * 0.34, height: size * 0.34)
            }
            .offset(y: -size * 0.14)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var eyesView: some View {
        let eyeColor: Color = mascot.accessory == .cloud ? .black.opacity(0.85) : .black.opacity(0.88)
        let eyeH: CGFloat = (verb == .staring) ? size * 0.14 : (blink ? size * 0.03 : size * 0.11)

        if mascot.accessory == .frogEyes || mascot.accessory == .antennas {
            // Smile below raised eyes
            Capsule()
                .fill(eyeColor)
                .frame(width: size * 0.16, height: size * 0.04)
                .offset(y: size * 0.06)
        } else if mascot.accessory == .wink {
            HStack(spacing: size * 0.12) {
                Capsule().fill(eyeColor).frame(width: size * 0.07, height: eyeH)
                Text(">")
                    .font(.system(size: size * 0.15, weight: .bold))
                    .foregroundColor(eyeColor)
            }
        } else {
            HStack(spacing: size * 0.12) {
                Capsule().fill(eyeColor).frame(width: size * 0.075, height: eyeH)
                Capsule().fill(eyeColor).frame(width: size * 0.075, height: eyeH)
            }
        }
    }

    @ViewBuilder
    private var frontAccessory: some View {
        switch mascot.accessory {
        case .beret:
            Capsule()
                .fill(Color(white: 0.14))
                .frame(width: size * 0.48, height: size * 0.18)
                .rotationEffect(.degrees(-10))
                .offset(x: -size * 0.02, y: -size * 0.30)
        case .cap:
            ZStack {
                Capsule()
                    .fill(Color(red: 0.12, green: 0.44, blue: 0.96))
                    .frame(width: size * 0.44, height: size * 0.18)
                Capsule()
                    .fill(Color(red: 0.10, green: 0.36, blue: 0.85))
                    .frame(width: size * 0.32, height: size * 0.08)
                    .offset(x: size * 0.18, y: size * 0.04)
            }
            .offset(y: -size * 0.30)
        case .glasses:
            HStack(spacing: size * 0.04) {
                Circle().stroke(Color.black, lineWidth: max(1.5, size * 0.03)).frame(width: size * 0.22, height: size * 0.22)
                Circle().stroke(Color.black, lineWidth: max(1.5, size * 0.03)).frame(width: size * 0.22, height: size * 0.22)
            }
            .offset(y: size * 0.03)
        case .sunglasses:
            HStack(spacing: size * 0.04) {
                Circle().fill(Color.black).frame(width: size * 0.22, height: size * 0.22)
                Circle().fill(Color.black).frame(width: size * 0.22, height: size * 0.22)
            }
            .offset(y: size * 0.03)
        case .bunnyBow:
            Image(systemName: "heart.fill")
                .font(.system(size: size * 0.16))
                .foregroundColor(Color(red: 0.96, green: 0.28, blue: 0.60))
                .offset(x: size * 0.14, y: -size * 0.34)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var verbOverlay: some View {
        switch verb {
        case .singing:
            Image(systemName: "music.note")
                .font(.system(size: size * 0.20, weight: .bold))
                .foregroundColor(mascot.primaryColor)
                .offset(x: size * 0.36, y: phase ? -size * 0.42 : -size * 0.26)
                .opacity(phase ? 1 : 0.4)
        case .crying:
            HStack(spacing: size * 0.22) {
                Image(systemName: "drop.fill")
                    .font(.system(size: size * 0.12))
                    .foregroundColor(.cyan)
                    .offset(y: phase ? size * 0.18 : size * 0.06)
                Image(systemName: "drop.fill")
                    .font(.system(size: size * 0.12))
                    .foregroundColor(.cyan)
                    .offset(y: phase ? size * 0.18 : size * 0.06)
            }
        case .drawing:
            Image(systemName: "pencil.tip")
                .font(.system(size: size * 0.22, weight: .bold))
                .foregroundColor(.orange)
                .offset(x: phase ? size * 0.34 : size * 0.24, y: size * 0.24)
        case .playing, .cheering:
            Image(systemName: "sparkles")
                .font(.system(size: size * 0.18, weight: .bold))
                .foregroundColor(.yellow)
                .offset(x: -size * 0.36, y: phase ? -size * 0.34 : -size * 0.22)
        case .dreaming:
            Image(systemName: "zzz")
                .font(.system(size: size * 0.16, weight: .bold))
                .foregroundColor(.secondary)
                .offset(x: size * 0.34, y: phase ? -size * 0.36 : -size * 0.24)
        default:
            EmptyView()
        }
    }
}

private struct AnyShape: Shape {
    private let builder: (CGRect) -> Path
    init<S: Shape>(_ wrapped: S) {
        self.builder = { rect in wrapped.path(in: rect) }
    }
    func path(in rect: CGRect) -> Path { builder(rect) }
}
