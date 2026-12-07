import SwiftUI
import UIKit

/// Extension detail view matching Screenshot_20261205-185645.jpg:
/// Circular Back + Title + Share, plugin icon + title + subtitle,
/// gradient Liquid Glass card with 3 clickable starter prompts, inline MCP Server connection,
/// and bottom in-app "Install plugin" pill (no broken external OAuth redirects).
struct PluginDetailView: View {
    let plugin: FablePlugin

    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    @State private var mcpURLInput = ""
    @State private var mcpTokenInput = ""
    @State private var isConnectingMCP = false
    @State private var mcpStatusMessage: String?
    @State private var mcpIsError = false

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

                    // Direct MCP Server Connection card (no broken Safari OAuth redirect)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Connect \(plugin.name) MCP Server")
                                .font(.system(size: 15, weight: .semibold))
                            Spacer()
                            if isInstalled {
                                Text("Enabled")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(.green)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.green.opacity(0.14), in: Capsule())
                            }
                        }

                        TextField("MCP URL (e.g. https://mcp.example.com/mcp)", text: $mcpURLInput)
                            .font(.system(size: 14))
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                        SecureField("Bearer Token / API Key (optional)", text: $mcpTokenInput)
                            .font(.system(size: 14))
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                        if let msg = mcpStatusMessage {
                            Text(msg)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(mcpIsError ? .red : .green)
                        }

                        Button {
                            connectMCP()
                        } label: {
                            HStack(spacing: 8) {
                                if isConnectingMCP {
                                    ProgressView().scaleEffect(0.8)
                                }
                                Text(isConnectingMCP ? "Connecting MCP..." : "Connect & Test MCP")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .fablePrimaryPill()
                        }
                        .buttonStyle(FablePressStyle())
                        .disabled(mcpURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isConnectingMCP)
                    }
                    .padding(16)
                    .fableGlass(radius: 24)
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                Button {
                    FableHaptics.success()
                    settingsStore.markPluginInstalled(plugin.id)
                } label: {
                    Text(isInstalled ? "Installed in FABLE" : "Install plugin")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(isInstalled ? Color.green : Color.black, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 4)
                }
                .buttonStyle(FablePressStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
    }

    private func connectMCP() {
        let urlStr = mcpURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !urlStr.isEmpty else { return }
        isConnectingMCP = true
        mcpStatusMessage = nil
        mcpIsError = false

        Task {
            do {
                let result = try await MCPClient.connectAndListTools(
                    serverURLString: urlStr,
                    bearerToken: mcpTokenInput
                )
                settingsStore.markPluginInstalled(plugin.id)
                settingsStore.addConnector(
                    name: "\(plugin.name) (\(result.serverName))",
                    mcpURL: urlStr,
                    bearerToken: mcpTokenInput,
                    discoveredTools: result.tools.map(\.name),
                    isConnected: true
                )
                mcpStatusMessage = "Connected! Discovered \(result.tools.count) MCP tool(s)."
                mcpIsError = false
                FableHaptics.success()
            } catch {
                mcpStatusMessage = error.localizedDescription
                mcpIsError = true
            }
            isConnectingMCP = false
        }
    }
}
