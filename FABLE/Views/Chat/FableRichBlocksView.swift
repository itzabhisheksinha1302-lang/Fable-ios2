import SwiftUI
import UIKit

/// Stacked Liquid Glass spec/feature card group matching Screenshot_20261206-095551.jpg
/// (e.g. ActivityKit / WidgetKit / SwiftUI rows with hairline dividers).
struct FableInfoGroupCard: View {
    let group: FableInfoGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let heading = group.heading, !heading.isEmpty {
                Text(heading)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 6)
            }

            ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: item.icon ?? "sparkles")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.primary)
                        Text(item.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                    Text(item.detail)
                        .font(.system(size: 14.5))
                        .foregroundColor(.secondary)
                        .lineSpacing(3)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)

                if index < group.items.count - 1 {
                    Divider()
                        .opacity(0.35)
                        .padding(.horizontal, 16)
                }
            }
        }
        .fableGlass(radius: 24)
    }
}

/// Source / citation pill chips matching Screenshot_20261206-095502.jpg & 095551.jpg.
struct FableSourcesRow: View {
    let sources: [FableSourceBadge]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sources) { src in
                    if let raw = src.url, let url = URL(string: raw) {
                        Button {
                            UIApplication.shared.open(url)
                        } label: {
                            pillContent(src.title, linked: true)
                        }
                        .buttonStyle(FablePressStyle())
                    } else {
                        pillContent(src.title, linked: false)
                    }
                }
            }
        }
    }

    private func pillContent(_ title: String, linked: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: linked ? "link" : "doc.text")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .fableGlassCapsule()
    }
}

/// Full-screen image viewer matching Screenshot_20261206-095622.jpg:
/// Pure black background, top-left circular 'X' button, top-right white 'Share' pill.
struct FullScreenImageViewer: View {
    let image: UIImage
    let onDismiss: () -> Void
    let onShare: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding(.horizontal, 12)

            VStack {
                HStack {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 42, height: 42)
                            .background(Color.white.opacity(0.16), in: Circle())
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("Close image viewer")

                    Spacer()

                    Button(action: onShare) {
                        Text("Share")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 20)
                            .frame(height: 40)
                            .background(Color.white, in: Capsule())
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("Share image")
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)

                Spacer()
            }
        }
    }
}


/// Architecture / process flow diagram card matching Screenshot_20261206-100034.jpg:
/// Stacked blue-tinted glass step nodes connected by downward arrows, plus optional 2-column split row.
struct FableFlowDiagramCard: View {
    let diagram: FableFlowDiagram

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(diagram.steps.enumerated()), id: \.offset) { index, step in
                VStack(spacing: 3) {
                    Text(step.title)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    if let sub = step.subtitle, !sub.isEmpty {
                        Text(sub)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity)
                .background(FablePalette.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if index < diagram.steps.count - 1 || (diagram.splitRow?.isEmpty == false) {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                }
            }

            if let split = diagram.splitRow, !split.isEmpty {
                HStack(spacing: 10) {
                    ForEach(split) { branch in
                        VStack(spacing: 3) {
                            Text(branch.title)
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.center)
                            if let sub = branch.subtitle, !sub.isEmpty {
                                Text(sub)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .fableGlass(radius: 16)
                    }
                }
            }

            if let caption = diagram.caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 12.5))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
        }
        .padding(16)
        .fableGlass(radius: 24)
    }
}
