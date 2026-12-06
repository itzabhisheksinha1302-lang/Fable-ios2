import SwiftUI
import WebKit

struct LiveWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if webView.url != url {
            webView.load(URLRequest(url: url))
        }
    }
}

/// Top-right Picture-in-Picture (PiP) live browser preview for Task mode.
/// Shows a real WKWebView of the active research/search URL and can be expanded or minimized.
struct TaskBrowserPiPView: View {
    let url: URL
    let isActive: Bool
    let onClose: () -> Void

    @State private var isExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isActive ? Color.green : Color.secondary)
                    .frame(width: 6, height: 6)
                Text(url.host ?? "Browser")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer()
                Button {
                    withAnimation(FableMotion.bouncy) {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: isExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.primary)
                }
                .accessibilityLabel(isExpanded ? "Minimize browser PiP" : "Expand browser PiP")

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                }
                .accessibilityLabel("Close browser PiP")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            Divider().opacity(0.25)

            LiveWebView(url: url)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(4)
        }
        .frame(
            width: isExpanded ? min(UIScreen.main.bounds.width - 28, 340) : 138,
            height: isExpanded ? 320 : 176
        )
        .fableGlass(radius: 20)
        .transition(.scale(scale: 0.85, anchor: .topTrailing).combined(with: .opacity))
    }
}
