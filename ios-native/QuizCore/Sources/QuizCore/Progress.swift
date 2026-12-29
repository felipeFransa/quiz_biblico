import Foundation

public struct PlayerProgress: Codable, Hashable, Sendable {
    public static let xpPerLevel = 150

    public var xp = 0
    public var streak = 0
    public var lastVisit: Date?
    public var answered = 0
    public var correct = 0
    public var completedQuizzes = 0
    public var perfectQuizzes = 0

    public init() {}

    public var level: Int { xp / Self.xpPerLevel + 1 }
    public var xpInLevel: Int { xp % Self.xpPerLevel }
    public var levelFraction: Double { Double(xpInLevel) / Double(Self.xpPerLevel) }
    public var accuracy: Double { answered == 0 ? 0 : Double(correct) / Double(answered) }

    /// Conta dias seguidos abrindo o app.
    public mutating func registerVisit(on date: Date, calendar: Calendar = .current) {
        guard let lastVisit else {
            streak = 1
            self.lastVisit = date
            return
        }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: lastVisit), to: calendar.startOfDay(for: date)
        ).day ?? 0
        guard days > 0 else { return }
        streak = days == 1 ? streak + 1 : 1
        self.lastVisit = date
    }

    /// Soma a partida e devolve o XP ganho: 30 por concluir, 10 por acerto e 50 de bônus sem erros.
    mutating func complete(correct score: Int, total: Int) -> Int {
        let isPerfect = score == total && total > 0
        let earned = 30 + score * 10 + (isPerfect ? 50 : 0)
        xp += earned
        answered += total
        correct += score
        completedQuizzes += 1
        if isPerfect { perfectQuizzes += 1 }
        return earned
    }
}

public enum Achievement: String, Codable, CaseIterable, Identifiable, Sendable {
    case firstStep, student, scribe, teacher, faithful, perfect

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .firstStep: "Primeiro Passo"
        case .student: "Estudioso"
        case .scribe: "Escriba"
        case .teacher: "Doutor da Lei"
        case .faithful: "Servo Fiel"
        case .perfect: "Perfeito em Cristo"
        }
    }

    public var detail: String {
        switch self {
        case .firstStep: "Responda sua primeira pergunta"
        case .student: "Responda 10 perguntas"
        case .scribe: "Responda 100 perguntas"
        case .teacher: "Responda 500 perguntas"
        case .faithful: "Abra o app 7 dias seguidos"
        case .perfect: "Conclua uma partida sem erros"
        }
    }

    public var target: Int {
        switch self {
        case .firstStep, .perfect: 1
        case .student: 10
        case .scribe: 100
        case .teacher: 500
        case .faithful: 7
        }
    }

    public func current(_ progress: PlayerProgress) -> Int {
        let value = switch self {
        case .firstStep, .student, .scribe, .teacher: progress.answered
        case .faithful: progress.streak
        case .perfect: progress.perfectQuizzes
        }
        return min(value, target)
    }
}

/// Tudo que pertence à pessoa e atravessa as conversas.
public struct Player: Codable, Hashable, Sendable {
    public var progress = PlayerProgress()
    /// Da vista há mais tempo para a mais recente.
    public private(set) var seenQuestions: [Int] = []
    /// Conquistas ficam guardadas: perder a sequência de dias não tira o "Servo Fiel".
    public var achievements: Set<Achievement> = []

    public init() {}

    mutating func see(_ question: Question) {
        seenQuestions.removeAll { $0 == question.id }
        seenQuestions.append(question.id)
    }

    @discardableResult
    public mutating func unlockAchievements() -> [Achievement] {
        let new = Achievement.allCases.filter {
            !achievements.contains($0) && $0.current(progress) >= $0.target
        }
        achievements.formUnion(new)
        return new
    }
}
