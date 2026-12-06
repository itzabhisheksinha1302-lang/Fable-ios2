import Foundation
import UIKit
import Combine
import BackgroundTasks

struct OutreachLead: Identifiable, Codable, Equatable {
    let id: UUID
    let businessName: String
    let recipientEmail: String
    let subject: String
    let analysis: String
    let pitchBody: String
    let createdAt: Date
    var deliveryStatus: String // "Generated", "Sent", "Send Failed"
}

@MainActor
final class OutreachService: ObservableObject {
    @Published private(set) var leads: [OutreachLead] = []
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var isProcessingCycle: Bool = false
    @Published private(set) var secondsUntilNextSend: Int = 0
    @Published var targetNiche: String = "Local clinics, luxury salons, and boutique agencies needing modern website & brand design"
    @Published var keepAwakeWhileRunning: Bool = true
    @Published var lastStatusMessage: String?

    static let intervalSeconds: Int = 600 // 10 minutes between emails

    static let bgRefreshIdentifier = "com.fableai.app.outreach.refresh"
    static let bgProcessingIdentifier = "com.fableai.app.outreach.processing"
    private static var hasRegisteredBGTasks = false

    func registerBackgroundTasks(onWorkCreated: @escaping (String, String) -> Void) {
        guard !Self.hasRegisteredBGTasks else { return }
        Self.hasRegisteredBGTasks = true

        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.bgRefreshIdentifier, using: nil) { [weak self] task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self?.handleBackgroundTask(refreshTask, onWorkCreated: onWorkCreated)
        }

        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.bgProcessingIdentifier, using: nil) { [weak self] task in
            guard let procTask = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self?.handleBackgroundTask(procTask, onWorkCreated: onWorkCreated)
        }
    }

    func scheduleBackgroundTasksIfNeeded() {
        guard isRunning else { return }

        let refresh = BGAppRefreshTaskRequest(identifier: Self.bgRefreshIdentifier)
        refresh.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(Self.intervalSeconds))
        try? BGTaskScheduler.shared.submit(refresh)

        let processing = BGProcessingTaskRequest(identifier: Self.bgProcessingIdentifier)
        processing.requiresNetworkConnectivity = true
        processing.requiresExternalPower = false
        processing.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(Self.intervalSeconds))
        try? BGTaskScheduler.shared.submit(processing)
    }

    private func handleBackgroundTask(_ task: BGTask, onWorkCreated: @escaping (String, String) -> Void) {
        scheduleBackgroundTasksIfNeeded()

        let workTask = Task { @MainActor [weak self] in
            guard let self, self.isRunning else {
                task.setTaskCompleted(success: true)
                return
            }
            await self.runSingleCycle(onWorkCreated: onWorkCreated)
            task.setTaskCompleted(success: true)
        }

        task.expirationHandler = {
            workTask.cancel()
        }
    }


    private let aiService: AIServiceProtocol
    private let settingsStore: SettingsStore
    private let networkMonitor: NetworkMonitoring
    private let storageURL: URL
    private var loopTask: Task<Void, Never>?

    init(
        aiService: AIServiceProtocol,
        settingsStore: SettingsStore,
        networkMonitor: NetworkMonitoring
    ) {
        self.aiService = aiService
        self.settingsStore = settingsStore
        self.networkMonitor = networkMonitor

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("FABLE", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storageURL = dir.appendingPathComponent("fable_outreach_leads.json")

        if let data = try? Data(contentsOf: storageURL),
           let saved = try? JSONDecoder().decode([OutreachLead].self, from: data) {
            self.leads = saved
        }
    }

    func startAutomation(onWorkCreated: @escaping (String, String) -> Void) {
        guard !isRunning else { return }
        guard settingsStore.hasAPIKeyConfigured else {
            lastStatusMessage = "Add your Gemini API key in Settings first."
            return
        }

        isRunning = true
        scheduleBackgroundTasksIfNeeded()
        lastStatusMessage = "Outreach active · 10-minute interval"
        if keepAwakeWhileRunning {
            UIApplication.shared.isIdleTimerDisabled = true
        }

        loopTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled && self.isRunning {
                await self.runSingleCycle(onWorkCreated: onWorkCreated)

                // 10-minute (600s) countdown between emails
                self.secondsUntilNextSend = Self.intervalSeconds
                while self.secondsUntilNextSend > 0 && !Task.isCancelled && self.isRunning {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    self.secondsUntilNextSend -= 1
                }
            }
        }
    }

    func stopAutomation() {
        isRunning = false
        BGTaskScheduler.shared.cancelAllTaskRequests()
        loopTask?.cancel()
        loopTask = nil
        secondsUntilNextSend = 0
        UIApplication.shared.isIdleTimerDisabled = false
        lastStatusMessage = "Outreach paused."
    }

    func runSingleCycle(onWorkCreated: @escaping (String, String) -> Void) async {
        guard !isProcessingCycle else { return }
        guard networkMonitor.isOnline else {
            lastStatusMessage = "Offline · waiting for connectivity."
            return
        }

        isProcessingCycle = true
        defer { isProcessingCycle = false }

        let existingNames = leads.prefix(20).map(\.businessName).joined(separator: ", ")
        let prompt = """
        Research and propose ONE realistic business prospect matching this target niche: "\(targetNiche)".
        Avoid repeating: [\(existingNames)].
        Analyze why they need design/redesign services and draft a concise, high-converting, human-sounding cold pitch email.
        Return ONLY valid JSON with keys:
        {"businessName":"...","recipientEmail":"...","subject":"...","analysis":"...","pitchBody":"..."}
        """

        let options = AIRequestOptions(
            apiKey: settingsStore.geminiAPIKey,
            modelName: settingsStore.settings.geminiModel,
            systemInstruction: "You are an outreach researcher and copywriter. Output strict JSON only.",
            contextWindowLimit: 4,
            timeoutSeconds: 45,
            preferStreaming: false
        )

        do {
            let raw = try await aiService.sendMessage(
                prompt: prompt,
                images: [],
                history: [],
                options: options,
                onEvent: { _ in }
            )

            guard let lead = parseLead(from: raw) else {
                lastStatusMessage = "Could not parse prospect JSON from AI response."
                return
            }

            var finalLead = lead
            let webhook = settingsStore.settings.outreachWebhookURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if !webhook.isEmpty, let url = URL(string: webhook), url.scheme == "https" {
                let sent = await postToEmailWebhook(url: url, lead: lead)
                finalLead.deliveryStatus = sent ? "Sent" : "Send Failed"
            } else {
                finalLead.deliveryStatus = "Drafted (No Webhook URL)"
            }

            leads.insert(finalLead, at: 0)
            persist()

            onWorkCreated(
                "Outreach: \(finalLead.businessName)",
                "Status: \(finalLead.deliveryStatus)\nTo: \(finalLead.recipientEmail)\nSubject: \(finalLead.subject)\n\nAnalysis:\n\(finalLead.analysis)\n\nPitch:\n\(finalLead.pitchBody)"
            )
            lastStatusMessage = "Processed \(finalLead.businessName) (\(finalLead.deliveryStatus))"
        } catch {
            lastStatusMessage = error.localizedDescription
        }
    }

    func clearLeads() {
        leads = []
        persist()
    }

    private func parseLead(from raw: String) -> OutreachLead? {
        guard let start = raw.firstIndex(of: "{"),
              let end = raw.lastIndex(of: "}") else {
            return nil
        }
        let jsonStr = String(raw[start...end])
        guard let data = jsonStr.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = dict["businessName"] as? String,
              let email = dict["recipientEmail"] as? String,
              let subject = dict["subject"] as? String,
              let analysis = dict["analysis"] as? String,
              let body = dict["pitchBody"] as? String else {
            return nil
        }
        return OutreachLead(
            id: UUID(),
            businessName: name,
            recipientEmail: email,
            subject: subject,
            analysis: analysis,
            pitchBody: body,
            createdAt: Date(),
            deliveryStatus: "Generated"
        )
    }

    private func postToEmailWebhook(url: URL, lead: OutreachLead) async -> Bool {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: String] = [
            "to": lead.recipientEmail,
            "subject": lead.subject,
            "body": lead.pitchBody,
            "businessName": lead.businessName
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return false }
        request.httpBody = body

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200..<300).contains(http.statusCode)
        } catch {
            return false
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(leads) else { return }
        try? data.write(to: storageURL, options: [.atomic])
    }
}
