import SwiftUI

struct OutreachView: View {
    @EnvironmentObject private var outreach: OutreachService
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    @State private var webhookInput = ""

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

                Text("Outreach")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    controlCard
                    leadsList
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            webhookInput = settingsStore.settings.outreachWebhookURL
        }
    }

    private var controlCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("10-Min Design Pitch Automation")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                if outreach.isRunning {
                    Text(formatCountdown(outreach.secondsUntilNextSend))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.green)
                        .monospacedDigit()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.14), in: Capsule())
                }
            }

            TextField("Target niche & location", text: $outreach.targetNiche)
                .font(.system(size: 14))
                .padding(.horizontal, 14)
                .frame(height: 44)
                .fableGlassCapsule()

            TextField("Apps Script / Email Webhook URL (https://...)", text: $webhookInput)
                .font(.system(size: 14))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .fableGlassCapsule()
                .onChange(of: webhookInput) { newVal in
                    settingsStore.updateOutreachWebhookURL(newVal)
                }

            Toggle("Keep screen awake for 24/7 loop", isOn: $outreach.keepAwakeWhileRunning)
                .font(.system(size: 14))

            Text("Note: iOS 15 suspends apps when locked or closed. Keep FABLE open with Keep Awake enabled (or trigger via your Apps Script scheduler) for strict 10-minute intervals.")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            HStack(spacing: 10) {
                Button {
                    if outreach.isRunning {
                        outreach.stopAutomation()
                    } else {
                        outreach.startAutomation { title, body in
                            viewModel.addWorkItem(title: title, body: body, category: .task)
                        }
                    }
                } label: {
                    Text(outreach.isRunning ? "Stop Loop" : "Start 10m Loop")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(outreach.isRunning ? Color.red : FablePalette.blue, in: Capsule())
                }
                .buttonStyle(FablePressStyle())

                Button {
                    Task {
                        await outreach.runSingleCycle { title, body in
                            viewModel.addWorkItem(title: title, body: body, category: .task)
                        }
                    }
                } label: {
                    Text("Run Now")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 18)
                        .frame(height: 46)
                        .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
                .disabled(outreach.isProcessingCycle)
            }

            if let status = outreach.lastStatusMessage {
                Text(status)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .fableGlass(radius: 26)
    }

    private var leadsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Researched Leads (\(outreach.leads.count))")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()
                if !outreach.leads.isEmpty {
                    Button("Clear") { outreach.clearLeads() }
                        .font(.system(size: 13))
                        .foregroundColor(.red)
                }
            }
            .padding(.horizontal, 4)

            ForEach(outreach.leads) { lead in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(lead.businessName)
                            .font(.system(size: 15.5, weight: .bold))
                        Spacer()
                        Text(lead.deliveryStatus)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(lead.deliveryStatus == "Sent" ? .green : .orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((lead.deliveryStatus == "Sent" ? Color.green : Color.orange).opacity(0.14), in: Capsule())
                    }
                    Text("\(lead.recipientEmail) · \(lead.subject)")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(.secondary)
                    Text(lead.pitchBody)
                        .font(.system(size: 13))
                        .foregroundColor(.primary)
                        .lineLimit(4)
                }
                .padding(14)
                .fableGlass(radius: 22)
            }
        }
    }

    private func formatCountdown(_ secs: Int) -> String {
        let m = secs / 60
        let s = secs % 60
        return String(format: "%02d:%02d", m, s)
    }
}
