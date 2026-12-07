import SwiftUI
import UIKit

struct ConnectorsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

    @State private var nameInput = ""
    @State private var urlInput = ""
    @State private var tokenInput = ""
    @State private var isConnecting = false
    @State private var statusMessage: String?
    @State private var statusIsError = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    router.navigate(to: .home)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())

                Text("Connectors")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Connect MCP Server")
                            .font(.system(size: 15, weight: .semibold))

                        TextField("Connector name (e.g. Linear, Notion MCP)", text: $nameInput)
                            .font(.system(size: 14.5))
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .fableGlassCapsule()

                        TextField("https://mcp.example.com/mcp", text: $urlInput)
                            .font(.system(size: 14.5))
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .fableGlassCapsule()

                        SecureField("Bearer Token / API Key (optional)", text: $tokenInput)
                            .font(.system(size: 14.5))
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .fableGlassCapsule()

                        if let msg = statusMessage {
                            Text(msg)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(statusIsError ? .red : .green)
                        }

                        Button {
                            connectMCP()
                        } label: {
                            HStack(spacing: 8) {
                                if isConnecting {
                                    ProgressView().scaleEffect(0.8)
                                }
                                Text(isConnecting ? "Connecting MCP..." : "Connect & Test MCP")
                                    .font(.system(size: 14.5, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .fablePrimaryPill()
                        }
                        .buttonStyle(FablePressStyle())
                        .disabled(nameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  || urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  || isConnecting)
                    }
                    .padding(16)
                    .fableGlass(radius: 26)

                    if !settingsStore.customConnectors.isEmpty {
                        ForEach(settingsStore.customConnectors) { conn in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(conn.name)
                                            .font(.system(size: 15.5, weight: .semibold))
                                        Text(conn.isConnected ? "Connected" : "Saved")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(conn.isConnected ? .green : .secondary)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background((conn.isConnected ? Color.green : Color.secondary).opacity(0.14), in: Capsule())
                                    }
                                    Text(conn.mcpURL)
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                    if !conn.discoveredTools.isEmpty {
                                        Text("\(conn.discoveredTools.count) MCP tool(s): \(conn.discoveredTools.prefix(3).joined(separator: ", "))")
                                            .font(.system(size: 11.5))
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    settingsStore.removeConnector(conn.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundColor(.red)
                                }
                            }
                            .padding(16)
                            .fableGlass(radius: 22)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
    }

    private func connectMCP() {
        let trimmedName = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedURL.isEmpty else { return }

        isConnecting = true
        statusMessage = nil
        statusIsError = false

        Task {
            do {
                let result = try await MCPClient.connectAndListTools(
                    serverURLString: trimmedURL,
                    bearerToken: tokenInput
                )
                settingsStore.addConnector(
                    name: trimmedName,
                    mcpURL: trimmedURL,
                    bearerToken: tokenInput,
                    discoveredTools: result.tools.map(\.name),
                    isConnected: true
                )
                statusMessage = "Connected to \(result.serverName) · \(result.tools.count) tool(s) discovered."
                statusIsError = false
                nameInput = ""
                urlInput = ""
                tokenInput = ""
                FableHaptics.success()
            } catch {
                statusMessage = error.localizedDescription
                statusIsError = true
            }
            isConnecting = false
        }
    }
}
