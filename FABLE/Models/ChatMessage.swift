import Foundation

enum MessageRole: String, Codable, Equatable {
    case user
    case assistant
    case system
}

enum MessageStatus: String, Codable, Equatable {
    case queued
    case sending
    case waitingForServer
    case receiving
    case completed
    case cancelled
    case failed

    var isInFlight: Bool {
        switch self {
        case .queued, .sending, .waitingForServer, .receiving:
            return true
        case .completed, .cancelled, .failed:
            return false
        }
    }

    var activeLabel: String {
        switch self {
        case .queued: return "Queued..."
        case .sending: return "Working..."
        case .waitingForServer: return "Fabricating..."
        case .receiving: return "Articulating..."
        case .completed: return "Completed"
        case .cancelled: return "Cancelled"
        case .failed: return "Failed"
        }
    }
}

struct ActivityLogStep: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let detail: String?
    let startedAt: Date
    var completedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        detail: String? = nil,
        startedAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.startedAt = startedAt
        self.completedAt = completedAt
    }

    var durationSeconds: Int? {
        guard let completedAt else { return nil }
        return max(0, Int(completedAt.timeIntervalSince(startedAt).rounded()))
    }
}

struct InteractiveChoiceCard: Codable, Equatable {
    let prompt: String
    let options: [String]
    var selectedOption: String?
    var isSubmitted: Bool
}

struct ChartPoint: Codable, Equatable, Identifiable {
    var id: String { label }
    let label: String
    let value: Double
}

struct FableChartData: Codable, Equatable {
    let title: String
    let subtitle: String?
    let kind: String // "bar" or "line"
    let points: [ChartPoint]
}

struct FableInfoCardItem: Codable, Equatable, Identifiable {
    var id: String { title }
    let icon: String?
    let title: String
    let detail: String
}

struct FableInfoGroup: Codable, Equatable {
    let heading: String?
    let items: [FableInfoCardItem]
}

struct FableSourceBadge: Codable, Equatable, Identifiable {
    var id: String { title }
    let title: String
    let url: String?
}


struct FableFlowStep: Codable, Equatable, Identifiable {
    var id: String { title }
    let title: String
    let subtitle: String?
}

struct FableFlowDiagram: Codable, Equatable {
    let steps: [FableFlowStep]
    let splitRow: [FableFlowStep]?
    let caption: String?
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let conversationId: UUID
    let role: MessageRole
    var content: String
    let createdAt: Date
    var status: MessageStatus
    var attachments: [AttachmentItem]
    var errorMessage: String?
    var activitySteps: [ActivityLogStep]
    var elapsedSeconds: Int?
    var interactiveCard: InteractiveChoiceCard?
    var chartData: FableChartData?
    var infoGroup: FableInfoGroup?
    var sources: [FableSourceBadge]
    var flowDiagram: FableFlowDiagram?

    init(
        id: UUID = UUID(),
        conversationId: UUID,
        role: MessageRole,
        content: String,
        createdAt: Date = Date(),
        status: MessageStatus = .completed,
        attachments: [AttachmentItem] = [],
        errorMessage: String? = nil,
        activitySteps: [ActivityLogStep] = [],
        elapsedSeconds: Int? = nil,
        interactiveCard: InteractiveChoiceCard? = nil,
        chartData: FableChartData? = nil,
        infoGroup: FableInfoGroup? = nil,
        sources: [FableSourceBadge] = [],
        flowDiagram: FableFlowDiagram? = nil
    ) {
        self.id = id
        self.conversationId = conversationId
        self.role = role
        self.content = content
        self.createdAt = createdAt
        self.status = status
        self.attachments = attachments
        self.errorMessage = errorMessage
        self.activitySteps = activitySteps
        self.elapsedSeconds = elapsedSeconds
        self.interactiveCard = interactiveCard
        self.chartData = chartData
        self.infoGroup = infoGroup
        self.sources = sources
        self.flowDiagram = flowDiagram
    }

    var formattedElapsed: String? {
        guard let seconds = elapsedSeconds, seconds >= 0 else { return nil }
        if seconds >= 60 {
            let mins = seconds / 60
            let rem = seconds % 60
            return "\(mins)m \(rem)s"
        }
        return "\(seconds)s"
    }
}
