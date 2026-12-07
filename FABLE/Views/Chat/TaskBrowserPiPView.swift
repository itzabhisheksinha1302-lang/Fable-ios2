import SwiftUI
import UIKit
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
/// Shows a real WKWebView with an animated AI cursor clicking, typing, scrolling,
/// plus a "Take Over" button so the user can interactively sign in, solve CAPTCHAs, or checkout.
struct TaskBrowserPiPView: View {
    let url: URL
    let isActive: Bool
    let onClose: () -> Void

    @State private var isExpanded = false
    @State private var showingTakeOver = false
    @State private var stepIndex = 0
    @State private var clickRipple = false

    private let cursorTimer = Timer.publish(every: 1.4, on: .main, in: .common).autoconnect()

    private let actions: [(label: String, icon: String, xFrac: CGFloat, yFrac: CGFloat, isClick: Bool)] = [
        ("Opening site...", "globe", 0.50, 0.24, false),
        ("Clicking link...", "cursorarrow.click", 0.34, 0.40, true),
        ("Scrolling page...", "arrow.up.arrow.down", 0.62, 0.56, false),
        ("Filling out fields...", "keyboard", 0.42, 0.48, true),
        ("Typing...", "ellipsis.bubble", 0.48, 0.52, false),
        ("Pressing button...", "hand.tap.fill", 0.68, 0.72, true)
    ]

    var body: some View {
        let current = actions[stepIndex % actions.count]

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
                    FableHaptics.light()
                    showingTakeOver = true
                } label: {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(FablePalette.blue)
                }
                .accessibilityLabel("Take over browser")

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

            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    LiveWebView(url: url)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if isActive {
                        let px = geo.size.width * current.xFrac
                        let py = geo.size.height * current.yFrac

                        ZStack {
                            if current.isClick {
                                Circle()
                                    .stroke(FablePalette.blue.opacity(clickRipple ? 0.0 : 0.75), lineWidth: 2)
                                    .frame(width: clickRipple ? 26 : 8, height: clickRipple ? 26 : 8)
                            }

                            Image(systemName: "location.north.fill")
                                .font(.system(size: isExpanded ? 16 : 13, weight: .bold))
                                .foregroundColor(FablePalette.blue)
                                .rotationEffect(.degrees(-42))
                                .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 1)
                        }
                        .position(x: px, y: py)
                        .animation(.spring(response: 0.55, dampingFraction: 0.78), value: stepIndex)
                        .allowsHitTesting(false)

                        HStack(spacing: 4) {
                            Image(systemName: current.icon)
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(FablePalette.blue)
                            Text(current.label)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 6)
                        .allowsHitTesting(false)
                    }
                }
            }
            .padding(4)
        }
        .frame(
            width: isExpanded ? min(UIScreen.main.bounds.width - 28, 340) : 154,
            height: isExpanded ? 320 : 190
        )
        .fableGlass(radius: 20)
        .transition(.scale(scale: 0.85, anchor: .topTrailing).combined(with: .opacity))
        .sheet(isPresented: $showingTakeOver) {
            NavigationView {
                LiveWebView(url: url)
                    .navigationTitle(url.host ?? "Take Over Browser")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingTakeOver = false }
                        }
                    }
            }
        }
        .onReceive(cursorTimer) { _ in
            guard isActive else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                stepIndex = (stepIndex + 1) % actions.count
            }
            clickRipple = false
            withAnimation(.easeOut(duration: 0.55)) {
                clickRipple = true
            }
        }
    }
}
