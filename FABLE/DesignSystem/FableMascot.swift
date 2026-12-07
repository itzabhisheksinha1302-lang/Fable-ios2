import SwiftUI

enum MascotMood {
    case idle
    case thinking
    case listening
}

/// Home page companion featuring the user's exact winking mascot logo (`fable_logo_mascot`)
/// performing live animated activities (no blue circle, no white dots).
struct FableMascotView: View {
    let mood: MascotMood

    @State private var currentVerb: MascotVerb = MascotVerb.allCases.randomElement() ?? .playing
    @State private var phase: Bool = false

    private let activityTimer = Timer.publish(every: 4.5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                FableMark()
                    .frame(width: 112, height: 112)
                    .offset(x: xOffset, y: yOffset)
                    .rotationEffect(.degrees(rotationAngle))
                    .scaleEffect(scaleAmount)

                activityOverlay
            }
            .frame(width: 128, height: 120)
            .contentShape(Rectangle())
            .onTapGesture {
                FableHaptics.light()
                withAnimation(FableMotion.bouncy) {
                    currentVerb = MascotVerb.allCases.randomElement() ?? .dancing
                }
            }

            Text(mood == .listening ? "Listening..." : (mood == .thinking ? "Thinking..." : currentVerb.rawValue))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(.secondary)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
        .onReceive(activityTimer) { _ in
            guard mood == .idle else { return }
            withAnimation(FableMotion.bouncy) {
                currentVerb = MascotVerb.allCases.randomElement() ?? .playing
            }
        }
        .accessibilityLabel("Fable mascot \(currentVerb.rawValue)")
    }

    private var xOffset: CGFloat {
        switch currentVerb {
        case .dancing, .firedUp: return phase ? 9 : -9
        case .drawing, .peeking: return phase ? 7 : -5
        default: return 0
        }
    }

    private var yOffset: CGFloat {
        switch currentVerb {
        case .playing, .cheering, .celebrating, .workingOut: return phase ? -10 : 4
        case .dancing, .loving, .singing: return phase ? -6 : 3
        case .crying: return phase ? 3 : 0
        default: return phase ? -4 : 2
        }
    }

    private var rotationAngle: Double {
        switch currentVerb {
        case .dancing, .workingOut: return phase ? 8 : -8
        case .singing, .loving: return phase ? 5 : -5
        case .drawing: return phase ? -6 : 6
        default: return 0
        }
    }

    private var scaleAmount: CGFloat {
        if mood == .listening {
            return phase ? 1.08 : 0.95
        }
        switch currentVerb {
        case .playing, .cheering, .celebrating: return phase ? 1.06 : 0.96
        default: return 1.0
        }
    }

    @ViewBuilder
    private var activityOverlay: some View {
        switch currentVerb {
        case .singing:
            Image(systemName: "music.note")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(FablePalette.blue)
                .offset(x: 46, y: phase ? -44 : -28)
        case .loving:
            Image(systemName: "heart.fill")
                .font(.system(size: 18))
                .foregroundColor(.pink)
                .offset(x: 42, y: phase ? -44 : -26)
        case .drawing:
            Image(systemName: "pencil.tip")
                .font(.system(size: 19, weight: .bold))
                .foregroundColor(.orange)
                .offset(x: phase ? 44 : 30, y: 26)
        case .crying:
            HStack(spacing: 24) {
                Image(systemName: "drop.fill").font(.system(size: 12)).foregroundColor(.cyan)
                Image(systemName: "drop.fill").font(.system(size: 12)).foregroundColor(.cyan)
            }
            .offset(y: phase ? 16 : 2)
        case .dreaming:
            Image(systemName: "zzz")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.secondary)
                .offset(x: 42, y: phase ? -42 : -28)
        case .firedUp:
            Image(systemName: "flame.fill")
                .font(.system(size: 19))
                .foregroundColor(.orange)
                .offset(y: phase ? -52 : -42)
        case .workingOut:
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(FablePalette.blue)
                .offset(x: 46, y: phase ? -36 : -24)
        case .reading:
            Image(systemName: "book.fill")
                .font(.system(size: 17))
                .foregroundColor(.teal)
                .offset(x: 44, y: 24)
        case .coding:
            Image(systemName: "laptopcomputer")
                .font(.system(size: 18))
                .foregroundColor(.indigo)
                .offset(x: 46, y: 26)
        default:
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.yellow)
                .offset(x: -44, y: phase ? -40 : -26)
        }
    }
}
