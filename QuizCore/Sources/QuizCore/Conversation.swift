import Foundation

public struct QuestionCard: Codable, Hashable, Sendable {
    public let number: Int
    public let total: Int
    public let text: String
    public let options: [String]
    public let answer: Int
    public internal(set) var selected: Int?
    /// A partida foi encerrada antes da resposta.
    public internal(set) var isClosed = false

    public var isOpen: Bool { selected == nil && !isClosed }

    public static func letter(_ index: Int) -> String {
        ["A", "B", "C", "D"][index]
    }
}

public struct Feedback: Codable, Hashable, Sendable {
    public let isCorrect: Bool
    public let text: String
    public let passage: Passage?
}

public struct QuizResult: Codable, Hashable, Sendable {
    public let category: Topic?
    public let score: Int
    public let total: Int
    public let xp: Int
    public let level: Int
    public let leveledUp: Bool
    public let newAchievements: [Achievement]

    public var isPerfect: Bool { score == total }
    public var percent: Int { total == 0 ? 0 : Int((Double(score) / Double(total) * 100).rounded()) }

    public var shareText: String {
        "Acertei \(percent)% no Bíblia Quiz e estou no nível \(level). Venha testar seus conhecimentos bíblicos!"
    }
}

public struct ChatMessage: Codable, Identifiable, Hashable, Sendable {
    public enum Content: Codable, Hashable, Sendable {
        case user(String)
        case text(String)
        case question(QuestionCard)
        case feedback(Feedback)
        case passage(intro: String, Passage)
        case categories(String)
        case progress(String)
        case result(text: String, QuizResult)
    }

    public let id: UUID
    public internal(set) var content: Content

    init(_ content: Content) {
        id = UUID()
        self.content = content
    }

    public var isFromUser: Bool {
        if case .user = content { true } else { false }
    }

    /// Texto corrido da mensagem, que a interface revela aos poucos.
    public var text: String {
        switch content {
        case .user(let text), .text(let text), .categories(let text), .progress(let text): text
        case .question(let card): card.text
        case .feedback(let feedback): feedback.text
        case .passage(let intro, _): intro
        case .result(let text, _): text
        }
    }
}

public struct QuizSession: Codable, Hashable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case awaitingAnswer, awaitingNext, finished, ended
    }

    public let category: Topic?
    public internal(set) var questions: [Question]
    public internal(set) var index = 0
    public internal(set) var score = 0
    public internal(set) var phase = Phase.awaitingAnswer
    var cardID: UUID?

    public var isActive: Bool { phase == .awaitingAnswer || phase == .awaitingNext }
    public var isLastQuestion: Bool { index == questions.count - 1 }
    var current: Question { questions[index] }
}

public struct Conversation: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public internal(set) var title: String
    public internal(set) var updatedAt: Date
    public internal(set) var messages: [ChatMessage] = []
    public internal(set) var quiz: QuizSession?

    public init(now: Date = .now) {
        id = UUID()
        title = "Nova conversa"
        updatedAt = now
    }

    public var isEmpty: Bool { messages.isEmpty }

    /// Evita guardar no histórico conversas que só abriram a lista de temas.
    public var shouldSave: Bool {
        quiz != nil || messages.contains {
            switch $0.content {
            case .passage, .progress: true
            default: false
            }
        }
    }
}
