import SwiftUI
import UIKit

struct ConnectorsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

    @State private var nameInput = ""
    @State private var urlInput = ""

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
                        Text("Add MCP / OAuth Connector")
                            .font(.system(size: 15, weight: .semibold))

                        TextField("Connector name (e.g. Linear)", text: $nameInput)
                            .font(.system(size: 14.5))
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .fableGlassCapsule()

                        TextField("https://mcp.example.com/authorize", text: $urlInput)
                            .font(.system(size: 14.5))
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .fableGlassCapsule()

                        Button {
                            let trimmedURL = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            settingsStore.addConnector(name: nameInput, mcpURL: trimmedURL)
                            if let url = URL(string: trimmedURL), url.scheme == "https" {
                                UIApplication.shared.open(url)
                            }
                            nameInput = ""
                            urlInput = ""
                        } label: {
                            Text("Connect & Authorize in Safari")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .fablePrimaryPill()
                        }
                        .buttonStyle(FablePressStyle())
                        .disabled(nameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  || urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(16)
                    .fableGlass(radius: 26)

                    if !settingsStore.customConnectors.isEmpty {
                        ForEach(settingsStore.customConnectors) { conn in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(conn.name)
                                        .font(.system(size: 15.5, weight: .semibold))
                                    Text(conn.mcpURL)
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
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
}
