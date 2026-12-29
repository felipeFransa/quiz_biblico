import Foundation

public enum ChatAction: Hashable, Sendable {
    case playMixed
    case play(Topic)
    case playAgain
    case chooseCategory
    case answer(Int)
    case next
    case endQuiz
    case verseOfDay
    case progress
    /// Tratada pela interface: abre o leitor da Bíblia.
    case readChapter(BibleReference)
}

public struct Suggestion: Identifiable, Hashable, Sendable {
    public let title: String
    public let symbol: String
    public let action: ChatAction
    public var id: String { title }

    public static let play = Suggestion(title: "Jogar agora", symbol: "play", action: .playMixed)
    public static let categories = Suggestion(title: "Escolher tema", symbol: "square.grid.2x2", action: .chooseCategory)
    public static let verse = Suggestion(title: "Versículo do dia", symbol: "sun.max", action: .verseOfDay)
    public static let progress = Suggestion(title: "Meu progresso", symbol: "chart.bar", action: .progress)
}

/// Conduz a conversa: recebe a escolha da pessoa e responde só com o conteúdo do app.
public struct ChatEngine: Sendable {
    public static let questionsPerQuiz = 10

    public let bible: Bible
    public let bank: QuestionBank
    var calendar = Calendar.current

    public init(bible: Bible, bank: QuestionBank) {
        self.bible = bible
        self.bank = bank
    }

    public static func bundled() throws -> ChatEngine {
        ChatEngine(bible: try .bundled(), bank: try .bundled())
    }

    // MARK: Entrada

    /// Botão ou sugestão tocada. O título aparece como mensagem da pessoa.
    /// Quando já há uma partida nesta conversa, iniciar outra abre uma nova conversa para preservar o resultado no histórico.
    public func perform(_ action: ChatAction, title: String, in chat: inout Conversation, player: inout Player, now: Date = .now) {
        if case .answer = action {
            guard chat.quiz?.phase == .awaitingAnswer else { return }
        }
        var action = action
        var title = title
        if startsNewConversation(action, in: chat) {
            if case .playAgain = action {
                let category = chat.quiz?.category
                action = category.map(ChatAction.play) ?? .playMixed
                title = category?.title ?? Suggestion.play.title
            }
            chat = Conversation(now: now)
        }
        append(.user(title), to: &chat)
        run(action, in: &chat, player: &player, now: now)
        chat.updatedAt = now
        updateTitle(&chat, fallback: title)
    }

    private func startsNewConversation(_ action: ChatAction, in chat: Conversation) -> Bool {
        guard chat.quiz != nil else { return false }
        return switch action {
        case .playMixed, .play, .playAgain, .chooseCategory: true
        case .answer, .next, .endQuiz, .verseOfDay, .progress, .readChapter: false
        }
    }

    public func suggestions(for chat: Conversation) -> [Suggestion] {
        guard let quiz = chat.quiz, !chat.isEmpty else {
            var items: [Suggestion] = [.play, .categories, .verse]
            if case .categories = chat.messages.last?.content {
                items.removeAll { $0.action == .chooseCategory }
            } else if case .passage = chat.messages.last?.content {
                items.removeAll { $0.action == .verseOfDay }
            }
            return items
        }
        switch quiz.phase {
        case .awaitingAnswer:
            return []
        case .awaitingNext:
            var items = [Suggestion(
                title: quiz.isLastQuestion ? "Ver resultado" : "Próxima pergunta", symbol: "arrow.right", action: .next
            )]
            if let reference = quiz.current.reference.flatMap(bible.reference) {
                items.append(Suggestion(title: "Ler capítulo", symbol: "book", action: .readChapter(reference)))
            }
            if !quiz.isLastQuestion {
                items.append(Suggestion(title: "Encerrar", symbol: "xmark", action: .endQuiz))
            }
            return items
        case .finished, .ended:
            var items = [
                Suggestion(title: "Jogar de novo", symbol: "arrow.counterclockwise", action: .playAgain),
                .categories, .verse, .progress,
            ]
            if case .passage = chat.messages.last?.content {
                items.removeAll { $0.action == .verseOfDay }
            } else if case .progress = chat.messages.last?.content {
                items.removeAll { $0.action == .progress }
            }
            return items
        }
    }

    // MARK: Respostas

    private func run(_ action: ChatAction, in chat: inout Conversation, player: inout Player, now: Date) {
        switch action {
        case .playMixed:
            start(nil, in: &chat, player: &player)
        case .play(let category):
            start(category, in: &chat, player: &player)
        case .playAgain:
            start(chat.quiz?.category, in: &chat, player: &player)
        case .chooseCategory:
            append(.categories("Sobre o que você quer jogar?"), to: &chat)
        case .answer(let index):
            answer(index, in: &chat, player: &player)
        case .next:
            advance(&chat, player: &player)
        case .endQuiz:
            guard let quiz = chat.quiz, quiz.isActive else { return }
            let answered = quiz.index + (quiz.phase == .awaitingNext ? 1 : 0)
            close(&chat)
            let score = answered == 0 ? "" : " Você acertou \(quiz.score) de \(answered)."
            append(.text("Partida encerrada.\(score) O XP só conta em partidas completas."), to: &chat)
        case .verseOfDay:
            guard let passage = verseOfDay(on: now) else { return }
            append(.passage(intro: "O versículo de hoje:", passage), to: &chat)
        case .progress:
            append(.progress(progressText(player.progress)), to: &chat)
        case .readChapter:
            break
        }
    }

    private func start(_ category: Topic?, in chat: inout Conversation, player: inout Player) {
        let (questions, areNew) = bank.draw(category, count: Self.questionsPerQuiz, seen: player.seenQuestions)
        guard !questions.isEmpty else {
            append(.text("Este tema ainda não tem perguntas."), to: &chat)
            return
        }

        chat.quiz = QuizSession(category: category, questions: questions)

        let topic = category?.title ?? "todos os temas"
        let intro = if !areNew {
            "Você já viu todas as perguntas sobre \(topic). Estas são as que você viu há mais tempo:"
        } else if questions.count == 1 {
            "Falta só 1 pergunta inédita sobre \(topic). Aqui vai:"
        } else if questions.count < Self.questionsPerQuiz {
            "Estas são as \(questions.count) perguntas inéditas que restam sobre \(topic). Vamos lá:"
        } else if category == nil {
            "São \(questions.count) perguntas de todos os temas. Vamos lá:"
        } else {
            "São \(questions.count) perguntas sobre \(topic). Vamos lá:"
        }
        append(.text(intro), to: &chat)
        ask(&chat, player: &player)
    }

    private func ask(_ chat: inout Conversation, player: inout Player) {
        guard var quiz = chat.quiz else { return }
        if bank.hasSeen(quiz.current, in: player.seenQuestions) {
            // Outra partida pode ter mostrado esta pergunta depois do sorteio.
            let subjects = Set(quiz.questions.map(\.subject))
            let (others, areNew) = bank.draw(quiz.category, count: .max, seen: player.seenQuestions)
            if areNew, let other = others.first(where: { !subjects.contains($0.subject) }) {
                quiz.questions[quiz.index] = other
                chat.quiz = quiz
            }
        }
        let question = quiz.current
        player.see(question)

        var order = Array(question.options.indices)
        if question.keepsLastOption == true {
            order = order.dropLast().shuffled() + order.suffix(1)
        } else {
            order.shuffle()
        }

        let message = ChatMessage(.question(QuestionCard(
            number: quiz.index + 1,
            total: quiz.questions.count,
            text: question.text,
            options: order.map { question.options[$0] },
            answer: order.firstIndex(of: question.answer) ?? 0
        )))
        chat.messages.append(message)
        chat.quiz?.cardID = message.id
        chat.quiz?.phase = .awaitingAnswer
    }

    private func answer(_ index: Int, in chat: inout Conversation, player: inout Player) {
        guard let quiz = chat.quiz, quiz.phase == .awaitingAnswer,
              let card = card(in: chat), card.options.indices.contains(index) else { return }
        let question = quiz.current
        let isCorrect = index == card.answer
        updateCard(&chat) { $0.selected = index }
        chat.quiz?.phase = .awaitingNext
        if isCorrect { chat.quiz?.score += 1 }

        let lead = isCorrect
            ? ["Isso mesmo!", "Certa resposta!", "Muito bem!"].randomElement()!
            : "Não foi dessa vez. A resposta certa é a letra \(QuestionCard.letter(card.answer))."
        // Sem versículo indicado, o começo do capítulo pouco diria sobre a resposta; "Ler capítulo" já leva até ele.
        let reference = question.reference.flatMap(bible.reference).flatMap { $0.verses == nil ? nil : $0 }
        append(.feedback(Feedback(
            isCorrect: isCorrect,
            text: "\(lead) \(question.explanation)",
            passage: reference.flatMap { bible.passage($0, limit: 2) }
        )), to: &chat)
    }

    private func advance(_ chat: inout Conversation, player: inout Player) {
        guard let quiz = chat.quiz, quiz.phase == .awaitingNext else { return }
        guard quiz.isLastQuestion else {
            chat.quiz?.index += 1
            ask(&chat, player: &player)
            return
        }

        chat.quiz?.phase = .finished
        let levelBefore = player.progress.level
        let xp = player.progress.complete(correct: quiz.score, total: quiz.questions.count)
        let result = QuizResult(
            category: quiz.category,
            score: quiz.score,
            total: quiz.questions.count,
            xp: xp,
            level: player.progress.level,
            leveledUp: player.progress.level > levelBefore,
            newAchievements: player.unlockAchievements()
        )
        let text = if result.isPerfect {
            "Partida perfeita! Você acertou todas."
        } else if result.percent >= 70 {
            "Muito bem! Você conhece bem o assunto."
        } else if result.percent >= 40 {
            "Bom caminho. Cada partida ensina um pouco mais."
        } else {
            "Continue lendo e tentando. As explicações acima ajudam bastante."
        }
        append(.result(text: text, result), to: &chat)
    }

    private func close(_ chat: inout Conversation) {
        updateCard(&chat) { if $0.selected == nil { $0.isClosed = true } }
        chat.quiz?.phase = .ended
    }

    // MARK: Conteúdo

    public func verseOfDay(on date: Date) -> Passage? {
        let start = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        let count = Self.dailyVerses.count
        let text = Self.dailyVerses[((days % count) + count) % count]
        return bible.reference(text).flatMap { bible.passage($0) }
    }

    private func progressText(_ progress: PlayerProgress) -> String {
        guard progress.completedQuizzes > 0 else {
            return "Você ainda não concluiu nenhuma partida. A primeira já rende XP."
        }
        let missing = PlayerProgress.xpPerLevel - progress.xpInLevel
        return "Você está no nível \(progress.level). Faltam \(missing) XP para o próximo."
    }

    // MARK: Apoio

    private func append(_ content: ChatMessage.Content, to chat: inout Conversation) {
        chat.messages.append(ChatMessage(content))
    }

    private func card(in chat: Conversation) -> QuestionCard? {
        guard let id = chat.quiz?.cardID,
              case .question(let card)? = chat.messages.last(where: { $0.id == id })?.content else { return nil }
        return card
    }

    private func updateCard(_ chat: inout Conversation, _ change: (inout QuestionCard) -> Void) {
        guard let id = chat.quiz?.cardID,
              let index = chat.messages.lastIndex(where: { $0.id == id }),
              case .question(var card) = chat.messages[index].content else { return }
        change(&card)
        chat.messages[index].content = .question(card)
    }

    /// O título acompanha a partida mais recente; sem partida, usa a primeira mensagem.
    private func updateTitle(_ chat: inout Conversation, fallback: String) {
        if let quiz = chat.quiz {
            chat.title = quiz.category?.title ?? "Todos os temas"
        } else if chat.messages.count(where: \.isFromUser) == 1 {
            chat.title = String(fallback.prefix(60))
        }
    }

    static let dailyVerses = [
        "João 3:16", "Salmos 23:1", "Filipenses 4:13", "Provérbios 3:5-6", "Isaías 41:10", "Romanos 8:28",
        "Josué 1:9", "Mateus 11:28", "Salmos 119:105", "Jeremias 29:11", "1 Coríntios 13:4", "Salmos 46:1",
        "Mateus 6:33", "Filipenses 4:6-7", "Isaías 40:31", "Romanos 12:2", "Salmos 27:1", "João 14:6",
        "Efésios 2:8-9", "Hebreus 11:1", "Salmos 37:5", "Mateus 5:9", "2 Timóteo 1:7", "Gálatas 5:22-23",
        "Salmos 121:1-2", "João 14:27", "1 Pedro 5:7", "Lamentações 3:22-23", "Provérbios 16:3", "Romanos 5:8",
        "Salmos 34:8", "Tiago 1:5", "Mateus 7:7", "2 Coríntios 5:17", "Salmos 91:1-2", "Colossenses 3:23",
        "Isaías 53:5", "João 8:12", "Salmos 103:2-3", "1 João 4:19", "Miquéias 6:8", "Romanos 8:38-39",
        "Provérbios 4:23", "Salmos 51:10", "João 15:5", "Hebreus 4:16", "Deuteronômio 6:5", "Salmos 118:24",
        "Efésios 4:32", "Mateus 28:20", "Naum 1:7", "Sofonias 3:17", "Salmos 19:1", "1 Tessalonicenses 5:16-18",
        "João 11:25", "Habacuque 3:18-19", "Salmos 139:14", "Romanos 15:13", "Apocalipse 21:4", "Números 6:24-26",
    ]
}
