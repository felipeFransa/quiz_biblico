import Foundation
import Testing
@testable import QuizCore

private let bible = try! Bible.bundled()
private let bank = try! QuestionBank.bundled()
private let engine = ChatEngine(bible: bible, bank: bank)

private func question(_ options: [String] = ["Noé", "Moisés", "Abraão", "Davi"], id: Int = 1, keepsLast: Bool? = nil) -> Question {
    Question(id: id, text: "P\(id)", options: options, answer: 0, category: .genesis,
             explanation: "Porque sim.", reference: "Gênesis 6:14", keepsLastOption: keepsLast)
}

private func openCard(_ chat: Conversation) throws -> QuestionCard {
    let card = chat.messages.compactMap { if case .question(let card) = $0.content { card } else { nil } }.last
    return try #require(card)
}

@Suite struct ContentTests {
    @Test func allQuestionsAreUsable() {
        #expect(bank.questions.count == 1033)
        #expect(Set(bank.questions.map(\.id)).count == 1033)
        for item in bank.questions {
            #expect(Set(item.options).count == 4 && item.options.indices.contains(item.answer), "\(item.text)")
            if let text = item.reference {
                #expect(bible.reference(text).flatMap { bible.passage($0) } != nil, "\(text)")
            }
        }
    }

    /// Falhou? Mesma coisa com outras palavras: junte os ids em Scripts/same_question.json.
    @Test func rephrasedQuestionsShareAGroup() {
        func words(_ text: String) -> Set<Substring> {
            Set(text.folded.split { !$0.isLetter && !$0.isNumber }.filter { $0.count > 3 }.map { $0.prefix(6) })
        }
        let byAnswer = Dictionary(grouping: bank.questions) { $0.options[$0.answer].folded }
        for questions in byAnswer.values {
            for (index, first) in questions.enumerated() {
                for second in questions.dropFirst(index + 1) where first.subject != second.subject {
                    let a = words(first.text), b = words(second.text)
                    let overlap = Double(a.intersection(b).count) / Double(max(1, a.union(b).count))
                    #expect(overlap < 0.5, "\(first.id) “\(first.text)” e \(second.id) “\(second.text)”")
                }
            }
        }
    }

    @Test func everyCategoryLastsTwoMatchesWithoutRepeating() {
        for category in Topic.allCases {
            let subjects = Set(bank.questions.filter { $0.category == category }.map(\.subject))
            #expect(subjects.count >= 2 * ChatEngine.questionsPerQuiz, "\(category)")
        }
    }

    @Test func dailyVersesExist() {
        for text in ChatEngine.dailyVerses {
            #expect(bible.reference(text)?.verses != nil, "\(text)")
        }
    }
}

/// Barra erros de digitação: toda palavra precisa existir na Bíblia ou em known-words.txt.
@Suite struct SpellingTests {
    private func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter }.map(String.init)
    }

    @Test func questionsOnlyUseKnownWords() throws {
        let list = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "known-words.txt")
        var known = Set(try String(contentsOf: list, encoding: .utf8).split(separator: "\n").map(String.init))
        for book in bible.books {
            known.formUnion(words(book.name))
            for verse in book.chapters.joined() { known.formUnion(words(verse)) }
        }
        for question in bank.questions {
            let unknown = ([question.text, question.explanation] + question.options).flatMap(words).filter { !known.contains($0) }
            #expect(unknown.isEmpty, "Pergunta \(question.id): corrija ou, se estiver certo, inclua em known-words.txt: \(unknown)")
        }
    }

    @Test func punctuationIsClean() {
        for question in bank.questions {
            #expect(question.text.contains(/\?”?$/), "Pergunta \(question.id) não termina em ?")
            for text in [question.text, question.explanation] + question.options {
                #expect(!text.contains(/\s\s|\s[,.;:?!]|[,;:][,.;:]/), "Pergunta \(question.id): espaço ou pontuação sobrando em “\(text)”")
            }
        }
    }
}

@Suite struct BibleTests {
    @Test func isComplete() {
        #expect(bible.books.count == 66)
        #expect(bible.newTestament.first?.name == "Mateus")
        // Livros que abriam vazios no app Flutter.
        for name in ["Atos", "Esdras", "1 Reis", "2 Reis"] {
            #expect(bible.book(named: name)?.chapters.isEmpty == false, "\(name)")
        }
    }

    @Test func textHasNoStraySymbols() {
        for book in bible.books {
            for (chapter, verses) in book.chapters.enumerated() {
                for (verse, text) in verses.enumerated() {
                    #expect(!text.isEmpty && !text.contains(/[^\p{L}\p{M}\s,.;:?!()\-'"“”‘’—–…]|\b(?:babilônia|macedônia|betânia)\b/),
                            "\(book.name) \(chapter + 1):\(verse + 1)")
                }
            }
        }
    }

    @Test func everyBookIsFoundByName() {
        for book in bible.books {
            #expect(bible.book(named: book.name)?.id == book.id)
            #expect(bible.book(named: book.name.lowercased())?.id == book.id)
        }
    }

    @Test(arguments: [
        ("João 3:16", "João 3:16"), ("joao 3.16", "João 3:16"), ("jo 3 16", "João 3:16"),
        ("Jó 3", "Jó 3"), ("salmo 23", "Salmos 23"), ("1co 13:4-7", "1 Coríntios 13:4-7"),
        ("II Reis 2:11", "2 Reis 2:11"), ("1º Samuel 17", "1 Samuel 17"), ("Atos 2:1", "Atos 2:1"),
        ("João 3:35-99", "João 3:35-36"), ("  ap 21:4 ", "Apocalipse 21:4"),
    ])
    func understandsReferences(input: String, expected: String) throws {
        #expect(bible.title(try #require(bible.reference(input))) == expected)
    }

    @Test func rejectsWhatDoesNotExist() {
        #expect(bible.lookup("João 99") == .chapterOutOfRange(book: "João", count: 21))
        #expect(bible.lookup("João 3:99") == .verseOutOfRange(chapterTitle: "João 3", count: 36))
        #expect(bible.lookup("João 3:0") == .verseOutOfRange(chapterTitle: "João 3", count: 36))
        for text in ["10", "3", "banana 3", "João", "", "1 2"] {
            #expect(bible.lookup(text) == .notAReference, "\(text)")
        }
        #expect(bible.lookup("João 99999999999999999999") == .notAReference)
    }

    @Test func crossesBookBoundaries() throws {
        let last = try #require(bible.reference("Malaquias 4"))
        #expect(bible.chapter(after: last, offset: 1).map(bible.title) == "Mateus 1")
        let first = try #require(bible.reference("Mateus 1"))
        #expect(bible.chapter(after: first, offset: -1).map(bible.title) == "Malaquias 4")
        #expect(bible.chapter(after: try #require(bible.reference("Gênesis 1")), offset: -1) == nil)
        #expect(bible.chapter(after: try #require(bible.reference("Apocalipse 22")), offset: 1) == nil)
    }
}

@Suite struct ProgressTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
    }

    @Test func streakCountsConsecutiveDays() {
        var progress = PlayerProgress()
        progress.registerVisit(on: date(1, hour: 23), calendar: calendar)
        #expect(progress.streak == 1)
        progress.registerVisit(on: date(2, hour: 0), calendar: calendar)
        progress.registerVisit(on: date(2, hour: 20), calendar: calendar)
        #expect(progress.streak == 2)
        progress.registerVisit(on: date(4), calendar: calendar)
        #expect(progress.streak == 1)
        progress.registerVisit(on: date(3), calendar: calendar)
        #expect(progress.streak == 1)
    }

    @Test func xpFollowsOriginalRules() {
        var progress = PlayerProgress()
        #expect(progress.complete(correct: 7, total: 10) == 100)
        #expect(progress.level == 1)
        #expect(progress.complete(correct: 10, total: 10) == 180)
        #expect(progress.level == 2)
        #expect(progress.xpInLevel == 130)
    }

    @Test func perfectAchievementSurvivesEarlierMistakes() {
        var player = Player()
        _ = player.progress.complete(correct: 1, total: 10)
        #expect(!player.unlockAchievements().contains(.perfect))
        _ = player.progress.complete(correct: 10, total: 10)
        #expect(player.unlockAchievements().contains(.perfect))
        #expect(player.unlockAchievements().isEmpty)
    }
}

@Suite struct ChatTests {
    @Test func playsAFullQuiz() throws {
        var chat = Conversation(), player = Player()
        engine.perform(.play(.acts), title: "Atos", in: &chat, player: &player)
        #expect(chat.title == "Atos")

        for number in 1...10 {
            let card = try openCard(chat)
            #expect(card.number == number && card.total == 10)
            // Erra só a primeira.
            let choice = number == 1 ? (card.answer + 1) % 4 : card.answer
            engine.perform(.answer(choice), title: card.options[choice], in: &chat, player: &player)
            guard case .feedback(let feedback) = chat.messages.last?.content else {
                Issue.record("faltou a explicação"); return
            }
            #expect(feedback.isCorrect == (number != 1))
            engine.perform(.next, title: "Próxima pergunta", in: &chat, player: &player)
        }

        guard case .result(_, let result) = chat.messages.last?.content else {
            Issue.record("faltou o resultado"); return
        }
        #expect(result.score == 9 && result.xp == 120 && !result.isPerfect)
        #expect(result.newAchievements == [.firstStep, .student])
        #expect(player.progress.answered == 10 && player.seenQuestions.count == 10)
        #expect(chat.quiz?.phase == .finished)
        #expect(engine.suggestions(for: chat).first?.action == .playAgain)
    }

    /// Joga partidas inteiras e devolve os assuntos na ordem em que apareceram.
    private func play(_ topic: Topic?, matches: Int, player: inout Player, engine: ChatEngine = engine) throws -> [[Int]] {
        try (0..<matches).map { _ in
            var chat = Conversation()
            engine.perform(topic.map(ChatAction.play) ?? .playMixed, title: "Jogar", in: &chat, player: &player)
            let count = try #require(chat.quiz?.questions.count)
            for _ in 0..<count {
                engine.perform(.answer(0), title: "x", in: &chat, player: &player)
                engine.perform(.next, title: "Próxima pergunta", in: &chat, player: &player)
            }
            return try #require(chat.quiz).questions.map(\.subject)
        }
    }

    @Test(arguments: [nil] + Topic.allCases.map(Optional.some))
    func noSubjectRepeatsUntilAllWereSeen(topic: Topic?) throws {
        let subjects = Set(bank.questions.filter { topic == nil || $0.category == topic }.map(\.subject))
        var player = Player()
        let matches = (subjects.count + 9) / 10
        let shown = try play(topic, matches: matches, player: &player).flatMap { $0 }
        #expect(shown.count == subjects.count && Set(shown) == subjects)
        // Depois do fim, volta pelas mais antigas, sem repetir o que acabou de aparecer.
        let again = try play(topic, matches: 1, player: &player)[0]
        #expect(Set(again).count == again.count)
        if subjects.count >= 20 { #expect(Set(again).isDisjoint(with: shown.suffix(10))) }
    }

    @Test func finishingAThemeDoesNotBringItBackInMixedMatches() throws {
        var player = Player()
        let theme = Set(try play(.acts, matches: 12, player: &player).flatMap { $0 })
        let mixed = try play(nil, matches: 30, player: &player).flatMap { $0 }
        #expect(theme.isDisjoint(with: mixed))
    }

    @Test func parallelMatchesDoNotShareQuestions() throws {
        let bank = QuestionBank(questions: (1...30).map { question(id: $0) })
        let engine = ChatEngine(bible: bible, bank: bank)
        var paused = Conversation(), player = Player()
        engine.perform(.playMixed, title: "Jogar", in: &paused, player: &player)
        let other = try play(nil, matches: 1, player: &player, engine: engine)[0]
        for _ in 0..<10 {
            engine.perform(.answer(0), title: "x", in: &paused, player: &player)
            engine.perform(.next, title: "Próxima pergunta", in: &paused, player: &player)
        }
        let resumed = try #require(paused.quiz).questions.map(\.subject)
        #expect(Set(resumed).count == 10 && Set(resumed).isDisjoint(with: other))
    }

    @Test func abandonedQuestionsStayUnseen() {
        var chat = Conversation(), player = Player()
        engine.perform(.playMixed, title: "Jogar agora", in: &chat, player: &player)
        engine.perform(.endQuiz, title: "Encerrar", in: &chat, player: &player)
        #expect(player.seenQuestions.count == 1)
        #expect(player.progress.xp == 0)
        #expect(chat.quiz?.phase == .ended)
        #expect(chat.quiz?.isActive == false)
        #expect((try? openCard(chat))?.isOpen == false)
        #expect(engine.suggestions(for: chat).first?.action == .playAgain)
    }

    @Test func playAgainStartsANewConversationKeepingThePreviousOne() {
        var chat = Conversation(), player = Player()
        engine.perform(.play(.acts), title: "Atos", in: &chat, player: &player)
        for _ in 0..<10 {
            engine.perform(.answer(0), title: "x", in: &chat, player: &player)
            engine.perform(.next, title: "Próxima pergunta", in: &chat, player: &player)
        }
        let finished = chat
        #expect(finished.quiz?.phase == .finished)

        engine.perform(.playAgain, title: "Jogar de novo", in: &chat, player: &player)
        #expect(chat.id != finished.id)
        #expect(chat.title == "Atos")
        #expect(chat.quiz?.category == .acts)
        #expect(chat.quiz?.isActive == true)
        #expect(chat.messages.first?.text == "Atos")
        #expect(finished.quiz?.phase == .finished)

        // Partida de todos os temas também abre nova conversa ao jogar de novo.
        var mixed = Conversation()
        engine.perform(.playMixed, title: "Jogar agora", in: &mixed, player: &player)
        engine.perform(.endQuiz, title: "Encerrar", in: &mixed, player: &player)
        let endedID = mixed.id
        engine.perform(.playAgain, title: "Jogar de novo", in: &mixed, player: &player)
        #expect(mixed.id != endedID)
        #expect(mixed.title == "Todos os temas")
        #expect(mixed.quiz?.category == nil)
        #expect(mixed.messages.first?.text == "Jogar agora")
    }

    @Test func choosingTopicAfterMatchStartsANewConversation() {
        var chat = Conversation(), player = Player()
        engine.perform(.play(.acts), title: "Atos", in: &chat, player: &player)
        engine.perform(.endQuiz, title: "Encerrar", in: &chat, player: &player)
        let firstID = chat.id

        engine.perform(.chooseCategory, title: "Escolher tema", in: &chat, player: &player)
        let pickerID = chat.id
        #expect(pickerID != firstID)
        #expect(!chat.shouldSave)

        engine.perform(.play(.chronology), title: "Cronologia", in: &chat, player: &player)
        #expect(chat.id == pickerID)
        #expect(chat.title == "Cronologia")
        #expect(chat.shouldSave)
    }

    @Test func suggestionsAvoidRepeatingCurrentScreen() {
        var chat = Conversation(), player = Player()
        engine.perform(.chooseCategory, title: "Escolher tema", in: &chat, player: &player)
        #expect(!engine.suggestions(for: chat).contains { $0.action == .chooseCategory })

        var verseChat = Conversation()
        engine.perform(.verseOfDay, title: "Versículo do dia", in: &verseChat, player: &player)
        #expect(!engine.suggestions(for: verseChat).contains { $0.action == .verseOfDay })
    }

    @Test func lastOptionStaysInPlace() throws {
        let bank = QuestionBank(questions: [question(["X", "Y", "Z", "Todas as alternativas estão corretas"], keepsLast: true)])
        for _ in 0..<30 {
            var chat = Conversation(), player = Player()
            ChatEngine(bible: bible, bank: bank).perform(.playMixed, title: "Jogar agora", in: &chat, player: &player)
            let card = try openCard(chat)
            #expect(card.options[3].hasPrefix("Todas"))
            #expect(card.options[card.answer] == "X")
        }
    }

    @Test(arguments: [("Juízes 16:4", true), ("Juízes 16", false)])
    func quotesOnlyTheVersesTheQuestionCites(reference: String, quotes: Bool) {
        let question = Question(id: 1, text: "P", options: ["a", "b"], answer: 0, category: .genesis, reference: reference)
        let engine = ChatEngine(bible: bible, bank: QuestionBank(questions: [question]))
        var chat = Conversation(), player = Player()
        engine.perform(.playMixed, title: "Jogar agora", in: &chat, player: &player)
        engine.perform(.answer(0), title: "a", in: &chat, player: &player)
        guard case .feedback(let feedback) = chat.messages.last?.content else {
            Issue.record("faltou a explicação"); return
        }
        #expect((feedback.passage != nil) == quotes)
        #expect(engine.suggestions(for: chat).contains { $0.title == "Ler capítulo" })
    }

    @Test func doubleTapCountsOnce() {
        var chat = Conversation(), player = Player()
        engine.perform(.playMixed, title: "Jogar agora", in: &chat, player: &player)
        engine.perform(.answer(0), title: "x", in: &chat, player: &player)
        let count = chat.messages.count
        engine.perform(.answer(1), title: "y", in: &chat, player: &player)
        #expect(chat.messages.count == count)
    }

    @Test func verseOfDayChangesDaily() {
        let now = Date.now
        #expect(engine.verseOfDay(on: now) != nil)
        #expect(engine.verseOfDay(on: now) != engine.verseOfDay(on: now.addingTimeInterval(86_400)))
        #expect(engine.verseOfDay(on: .distantPast) != nil)
    }
}

@Suite struct StoreTests {
    @Test func roundTripsAndSurvivesCorruption() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = Store(root: root)
        var chat = Conversation(), player = Player()
        engine.perform(.playMixed, title: "Jogar agora", in: &chat, player: &player)
        engine.perform(.answer(0), title: "A", in: &chat, player: &player)
        engine.perform(.verseOfDay, title: "Versículo do dia", in: &chat, player: &player)

        try store.save(player)
        try store.save(chat)
        #expect(store.loadPlayer() == player)
        #expect(store.loadConversations() == [chat])

        try Data("{".utf8).write(to: root.appending(path: "player.json"))
        #expect(store.loadPlayer() == Player())
        #expect(FileManager.default.fileExists(atPath: root.appending(path: "player-ilegivel.json").path))

        try store.delete(chat.id)
        #expect(store.loadConversations().isEmpty)
    }
}
