import Foundation

enum MessageFeedback: String, Codable, Equatable {
    case up
    case down
}


enum FableStatusVerbs {
    static let all: [String] = [
        "Fabricating...", "Articulating...", "Contemplating...", "Imagining...", "Cooking...",
        "Creating...", "Synthesizing...", "Weaving...", "Drafting...", "Sculpting...",
        "Distilling...", "Composing...", "Formulating...", "Conjuring...", "Brainstorming...",
        "Architecting...", "Analyzing...", "Deciphering...", "Mapping...", "Refining...",
        "Polishing...", "Assembling...", "Brewing...", "Sparking...", "Illuminating...",
        "Sketching...", "Structuring...", "Deconstructing...", "Connecting...", "Exploring...",
        "Calculating...", "Reasoning...", "Evaluating...", "Organizing...", "Translating...",
        "Framing...", "Shaping...", "Designing...", "Crafting...", "Forging...",
        "Spinning...", "Threading...", "Charting...", "Tracing...", "Measuring...",
        "Calibrating...", "Tuning...", "Aligning...", "Balancing...", "Blending...",
        "Focusing...", "Scanning...", "Filtering...", "Indexing...", "Sorting...",
        "Gathering...", "Harvesting...", "Mining...", "Discovering...", "Uncovering...",
        "Inspecting...", "Examining...", "Reviewing...", "Verifying...", "Validating...",
        "Testing...", "Probing...", "Checking...", "Auditing...", "Simulating...",
        "Modeling...", "Projecting...", "Forecasting...", "Estimating...", "Optimizing...",
        "Simplifying...", "Clarifying...", "Summarizing...", "Condensing...", "Expanding...",
        "Unfolding...", "Unraveling...", "Decoding...", "Interpreting...", "Extracting...",
        "Rendering...", "Illustrating...", "Visualizing...", "Staging...", "Orchestrating...",
        "Directing...", "Choreographing...", "Harmonizing...", "Resonating...", "Generating...",
        "Iterating...", "Evolving...", "Transforming...", "Elevating...", "Finalizing..."
    ]

    static func random() -> String {
        all.randomElement() ?? "Working..."
    }
}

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

struct QuizQuestionItem: Codable, Equatable, Identifiable {
    var id: String { prompt }
    let prompt: String
    let hint: String?
    let options: [String]
    let correctIndex: Int?
    let explanation: String?
}

struct InteractiveChoiceCard: Codable, Equatable {
    let prompt: String
    let options: [String]
    var selectedOption: String?
    var isSubmitted: Bool
    let title: String?
    let questions: [QuizQuestionItem]?

    init(
        prompt: String,
        options: [String],
        selectedOption: String? = nil,
        isSubmitted: Bool = false,
        title: String? = nil,
        questions: [QuizQuestionItem]? = nil
    ) {
        self.prompt = prompt
        self.options = options
        self.selectedOption = selectedOption
        self.isSubmitted = isSubmitted
        self.title = title
        self.questions = questions
    }

    var normalizedQuestions: [QuizQuestionItem] {
        if let q = questions, !q.isEmpty {
            return q
        }
        return [QuizQuestionItem(prompt: prompt, hint: nil, options: options, correctIndex: nil, explanation: nil)]
    }
}

struct ChartPoint: Codable, Equatable, Identifiable {
    var id: String { label }
    let label: String
    let value: Double
}

struct FableChartData: Codable, Equatable {
    let title: String
    let subtitle: String?
    let kind: String // "bar", "line", "rings", or "equation"
    let points: [ChartPoint]
    let equation: String?

    init(title: String, subtitle: String?, kind: String, points: [ChartPoint], equation: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.points = points
        self.equation = equation
    }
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


struct FableDocumentData: Codable, Equatable {
    let title: String
    let body: String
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
    var webImageURLs: [String]? = nil
    var flowDiagram: FableFlowDiagram?
    var generatedImages: [AttachmentItem]
    var documentData: FableDocumentData?
    var followUps: [String]
    var feedback: MessageFeedback?
    var activeVerb: String?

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
        webImageURLs: [String]? = nil,
        flowDiagram: FableFlowDiagram? = nil,
        generatedImages: [AttachmentItem] = [],
        documentData: FableDocumentData? = nil,
        followUps: [String] = [],
        feedback: MessageFeedback? = nil,
        activeVerb: String? = nil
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
        self.webImageURLs = webImageURLs
        self.flowDiagram = flowDiagram
        self.generatedImages = generatedImages
        self.documentData = documentData
        self.followUps = followUps
        self.feedback = feedback
        self.activeVerb = activeVerb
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
