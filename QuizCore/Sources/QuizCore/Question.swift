import Foundation

public enum Difficulty: String, Codable, Sendable {
    case easy, medium, hard
}

public enum Topic: String, Codable, CaseIterable, Identifiable, Sendable {
    case oldTestament, newTestament, gospels, epistles, acts, genesis, exodus, psalms
    case prophets, revelation, characters, women, miracles, parables, geography, chronology

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .oldTestament: "Antigo Testamento"
        case .newTestament: "Novo Testamento"
        case .gospels: "Evangelhos"
        case .epistles: "Epístolas"
        case .acts: "Atos"
        case .genesis: "Gênesis"
        case .exodus: "Êxodo"
        case .psalms: "Salmos e sabedoria"
        case .prophets: "Profetas"
        case .revelation: "Apocalipse"
        case .characters: "Personagens"
        case .women: "Mulheres da Bíblia"
        case .miracles: "Milagres"
        case .parables: "Parábolas"
        case .geography: "Geografia bíblica"
        case .chronology: "Cronologia"
        }
    }
}

public struct Question: Codable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let text: String
    public let options: [String]
    public let answer: Int
    public let category: Topic
    public let difficulty: Difficulty
    public let explanation: String
    public let reference: String?
    /// Alternativas como "Todas as alternativas estão corretas" precisam continuar por último.
    public let keepsLastOption: Bool?
    /// Comum às perguntas que cobram a mesma coisa com outras palavras.
    public let group: Int?

    var subject: Int { group ?? id }

    public init(
        id: Int, text: String, options: [String], answer: Int, category: Topic,
        difficulty: Difficulty = .easy, explanation: String = "", reference: String? = nil,
        keepsLastOption: Bool? = nil, group: Int? = nil
    ) {
        self.id = id
        self.text = text
        self.options = options
        self.answer = answer
        self.category = category
        self.difficulty = difficulty
        self.explanation = explanation
        self.reference = reference
        self.keepsLastOption = keepsLastOption
        self.group = group
    }
}

public struct QuestionBank: Sendable {
    public let questions: [Question]

    public init(questions: [Question]) {
        self.questions = questions
    }

    public static func bundled() throws -> QuestionBank {
        guard let url = Bundle.module.url(forResource: "questions", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return QuestionBank(questions: try JSONDecoder().decode([Question].self, from: Data(contentsOf: url)))
    }

    func hasSeen(_ question: Question, in seen: [Int]) -> Bool {
        let seen = Set(seen)
        return questions.contains { $0.subject == question.subject && seen.contains($0.id) }
    }

    /// Sorteia perguntas de assuntos ainda não vistos, no máximo uma por assunto.
    /// Quando o tema se esgota, voltam as vistas há mais tempo.
    /// - Parameter seen: perguntas já vistas, da mais antiga para a mais recente.
    func draw(_ category: Topic?, count: Int, seen: [Int]) -> (questions: [Question], areNew: Bool) {
        let lastSeen = Dictionary(seen.enumerated().map { ($1, $0) }, uniquingKeysWith: max)
        let subjectLastSeen = Dictionary(
            questions.compactMap { question in lastSeen[question.id].map { (question.subject, $0) } },
            uniquingKeysWith: max
        )
        let pool = Dictionary(grouping: questions.filter { category == nil || $0.category == category }, by: \.subject)

        let new = pool.filter { subjectLastSeen[$0.key] == nil }.compactMap { $0.value.randomElement() }
        if !new.isEmpty { return (Array(new.shuffled().prefix(count)), true) }

        let oldest = pool.sorted { subjectLastSeen[$0.key, default: -1] < subjectLastSeen[$1.key, default: -1] }.prefix(count)
        // De cada assunto, prefere a versão que a pessoa não vê há mais tempo.
        return (oldest.compactMap { $0.value.min { lastSeen[$0.id, default: -1] < lastSeen[$1.id, default: -1] } }.shuffled(), false)
    }
}
