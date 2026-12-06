import SwiftUI

/// Displays the exact plush mascot sprite from Assets.xcassets (`mascot_<id>`)
/// with live SwiftUI animations for every verb (Playing, Dancing, Singing, Staring,
/// Crying, Drawing, Dreaming, Cheering).
struct MascotCharacterView: View {
    let mascot: FableMascotProfile
    var verb: MascotVerb = .playing
    var size: CGFloat = 76
    var animated: Bool = false

    @State private var phase: Bool = false

    var body: some View {
        ZStack {
            Image("mascot_\(mascot.id)")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)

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
        }
    }

    private var animatedXOffset: CGFloat {
        guard animated else { return 0 }
        switch verb {
        case .dancing: return phase ? 8 : -8
        case .drawing: return phase ? 5 : -5
        default: return 0
        }
    }

    private var animatedYOffset: CGFloat {
        guard animated else { return 0 }
        switch verb {
        case .playing, .cheering: return phase ? -12 : 4
        case .dancing: return phase ? -7 : 3
        case .singing, .dreaming: return phase ? -6 : 3
        case .crying: return phase ? 2 : 0
        default: return 0
        }
    }

    private var animatedRotation: Double {
        guard animated else { return 0 }
        switch verb {
        case .dancing: return phase ? 9 : -9
        case .singing: return phase ? 5 : -5
        case .drawing: return phase ? -6 : 6
        default: return 0
        }
    }

    private var animatedScale: CGFloat {
        guard animated else { return 1.0 }
        switch verb {
        case .playing, .cheering: return phase ? 1.07 : 0.95
        case .staring: return phase ? 1.05 : 1.0
        default: return 1.0
        }
    }

    @ViewBuilder
    private var verbOverlay: some View {
        switch verb {
        case .singing:
            Image(systemName: "music.note")
                .font(.system(size: size * 0.22, weight: .bold))
                .foregroundColor(mascot.primaryColor)
                .offset(x: size * 0.38, y: phase ? -size * 0.42 : -size * 0.24)
                .opacity(phase ? 1 : 0.4)
        case .crying:
            HStack(spacing: size * 0.24) {
                Image(systemName: "drop.fill").font(.system(size: size * 0.14)).foregroundColor(.cyan)
                    .offset(y: phase ? size * 0.18 : size * 0.04)
                Image(systemName: "drop.fill").font(.system(size: size * 0.14)).foregroundColor(.cyan)
                    .offset(y: phase ? size * 0.18 : size * 0.04)
            }
        case .drawing:
            Image(systemName: "pencil.tip").font(.system(size: size * 0.22, weight: .bold)).foregroundColor(.orange)
                .offset(x: phase ? size * 0.36 : size * 0.24, y: size * 0.26)
        case .playing, .cheering:
            Image(systemName: "sparkles").font(.system(size: size * 0.20, weight: .bold)).foregroundColor(.yellow)
                .offset(x: -size * 0.38, y: phase ? -size * 0.36 : -size * 0.22)
        case .dreaming:
            Image(systemName: "zzz").font(.system(size: size * 0.18, weight: .bold)).foregroundColor(.secondary)
                .offset(x: size * 0.36, y: phase ? -size * 0.38 : -size * 0.24)
        default:
            EmptyView()
        }
    }
}
