import SwiftUI
import UIKit

/// Extension detail view matching Screenshot_20261205-185645.jpg:
/// Circular Back + Title + Share, plugin icon + title + subtitle,
/// gradient Liquid Glass card with 3 clickable starter prompts, and bottom
/// "Install plugin" pill that opens the MCP/OAuth URL in Safari.
struct PluginDetailView: View {
    let plugin: FablePlugin

    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    private var isInstalled: Bool {
        settingsStore.settings.installedPluginIds.contains(plugin.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: Back | Name | Share
            HStack {
                Button {
                    router.navigate(to: .plugins)
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 40, height: 40)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Back to Plugins")

                Spacer()

                Text(plugin.name)
                    .font(.system(size: 16.5, weight: .semibold))

                Spacer()

                Button {
                    router.presentShare(text: "\(plugin.name) plugin for FABLE: \(plugin.mcpAuthURL.absoluteString)")
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 40, height: 40)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Share \(plugin.name)")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Badge + Title + Subtitle
                    VStack(alignment: .leading, spacing: 8) {
                        Text(plugin.badgeText)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.primary)
                            .frame(width: 56, height: 56)
                            .fableGlass(radius: 16)

                        Text(plugin.name)
                            .font(.system(size: 30, weight: .bold))
                            .padding(.top, 2)

                        Text(plugin.subtitle)
                            .font(.system(size: 15))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 18)

                    // Gradient container with 3 starter prompt cards
                    VStack(spacing: 12) {
                        ForEach(plugin.starterPrompts, id: \.self) { prompt in
                            Button {
                                if !isInstalled {
                                    settingsStore.markPluginInstalled(plugin.id)
                                }
                                viewModel.createNewConversation(mode: .chat)
                                viewModel.draftText = prompt
                                router.navigate(to: .chat)
                            } label: {
                                HStack(spacing: 12) {
                                    Text(prompt)
                                        .font(.system(size: 14.5, weight: .regular))
                                        .foregroundColor(.primary)
                                        .multilineTextAlignment(.leading)
                                        .lineSpacing(3)

                                    Spacer(minLength: 6)

                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.primary)
                                        .frame(width: 34, height: 34)
                                        .background(Color.primary.opacity(0.08), in: Circle())
                                }
                                .padding(16)
                                .fableGlass(radius: 22)
                            }
                            .buttonStyle(FablePressStyle())
                        }
                    }
                    .padding(14)
                    .background(
                        LinearGradient(
                            colors: plugin.accentColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 28, style: .continuous)
                    )
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                Button {
                    settingsStore.markPluginInstalled(plugin.id)
                    UIApplication.shared.open(plugin.mcpAuthURL)
                } label: {
                    Text(isInstalled ? "Authorize in Safari (Installed)" : "Install plugin")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color.black, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 4)
                }
                .buttonStyle(FablePressStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
    }
}
