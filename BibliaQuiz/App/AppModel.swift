import OSLog
import QuizCore
import SwiftUI

enum Sheet: Identifiable, Hashable {
    case chapter(BibleReference)
    case history

    var id: Self { self }
}

enum AppTab: Hashable {
    case play, bible, achievements, settings
}

@Observable
final class AppModel {
    enum Cue { case correct, wrong, levelUp }

    private(set) var engine: ChatEngine?
    private(set) var loadFailed = false
    private(set) var player: Player
    private(set) var history: [Conversation]
    private(set) var chat = Conversation()
    var sheet: Sheet?
    var tab = AppTab.play

    // Revelação das respostas. O conteúdo já está salvo; aqui só se controla o que aparece na tela.
    private(set) var isThinking = false
    private(set) var hidden: Set<UUID> = []
    private(set) var streaming: (id: UUID, words: Int)?
    private(set) var cue: (kind: Cue, count: Int)?

    private let store: Store
    private let sounds = SoundPlayer()
    private var revealTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "BibliaQuiz", category: "dados")

    init(store: Store = .applicationSupport()) {
        self.store = store
        player = store.loadPlayer()
        history = store.loadConversations()
    }

    func load() async {
        guard engine == nil else { return }
        loadFailed = false
        do {
            engine = try await Task.detached(priority: .userInitiated) { try ChatEngine.bundled() }.value
        } catch {
            logger.error("Conteúdo não carregou: \(error)")
            loadFailed = true
        }
    }

    func registerVisit() {
        player.progress.registerVisit(on: .now)
        player.unlockAchievements()
        savePlayer()
    }

    // MARK: Conversa

    var isRevealing: Bool { isThinking || streaming != nil || !hidden.isEmpty }

    var visibleMessages: [ChatMessage] {
        hidden.isEmpty ? chat.messages : chat.messages.filter { !hidden.contains($0.id) }
    }

    var suggestions: [Suggestion] {
        guard let engine, !isRevealing else { return [] }
        return engine.suggestions(for: chat)
    }

    func perform(_ action: ChatAction, title: String) {
        if case .readChapter(let reference) = action {
            sheet = .chapter(reference)
            return
        }
        update { engine, chat, player in
            engine.perform(action, title: title, in: &chat, player: &player)
        }
    }

    private func update(_ change: (ChatEngine, inout Conversation, inout Player) -> Void) {
        guard let engine else { return }
        finishReveal()
        let previousID = chat.id
        let count = chat.messages.count
        change(engine, &chat, &player)
        let new = chat.id == previousID ? Array(chat.messages.dropFirst(count)) : chat.messages
        guard !new.isEmpty else { return }

        savePlayer()
        saveChat()
        playCue(for: new)
        reveal(new.filter { !$0.isFromUser })
    }

    func startNewChat() {
        finishReveal()
        chat = Conversation()
    }

    func open(_ conversation: Conversation) {
        finishReveal()
        chat = conversation
        sheet = nil
    }

    func delete(_ conversation: Conversation) {
        do {
            try store.delete(conversation.id)
        } catch {
            logger.error("Conversa não foi apagada: \(error)")
            return
        }
        history.removeAll { $0.id == conversation.id }
        if chat.id == conversation.id {
            finishReveal()
            chat = Conversation()
        }
    }

    func deleteHistory() {
        history.forEach(delete)
    }

    // MARK: Revelação

    /// Mostra tudo imediatamente.
    func finishReveal() {
        revealTask?.cancel()
        revealTask = nil
        hidden = []
        streaming = nil
        isThinking = false
    }

    private func reveal(_ messages: [ChatMessage]) {
        guard !messages.isEmpty else { return }
        if UIAccessibility.isVoiceOverRunning {
            AccessibilityNotification.Announcement(messages.map(\.text).joined(separator: " ")).post()
            return
        }
        if UIAccessibility.isReduceMotionEnabled { return }

        hidden = Set(messages.map(\.id))
        isThinking = true
        revealTask = Task {
            for message in messages {
                isThinking = true
                try? await Task.sleep(for: .milliseconds(message.id == messages[0].id ? 420 : 220))
                if Task.isCancelled { return }

                let words = message.text.split(separator: " ").count
                let pause = Duration.milliseconds(min(30, 1400 / max(words, 1)))
                isThinking = false
                streaming = (message.id, 0)
                hidden.remove(message.id)
                for count in 1...max(words, 1) {
                    streaming = (message.id, count)
                    try? await Task.sleep(for: pause)
                    if Task.isCancelled { return }
                }
                withAnimation(.smooth(duration: 0.3)) { streaming = nil }
            }
        }
    }

    // MARK: Apoio

    private func playCue(for messages: [ChatMessage]) {
        for message in messages {
            switch message.content {
            case .feedback(let feedback): play(feedback.isCorrect ? .correct : .wrong)
            case .result(_, let result) where result.leveledUp || result.isPerfect: play(.levelUp)
            default: break
            }
        }
    }

    private func play(_ kind: Cue) {
        cue = (kind, (cue?.count ?? 0) + 1)
        guard Preference.isOn(Preference.sounds) else { return }
        switch kind {
        case .correct: sounds.play("correct")
        case .wrong: sounds.play("incorrect")
        case .levelUp: sounds.play("levelup")
        }
    }

    private func savePlayer() {
        do { try store.save(player) } catch { logger.error("Progresso não foi salvo: \(error)") }
    }

    private func saveChat() {
        guard chat.shouldSave else { return }
        history.removeAll { $0.id == chat.id }
        history.insert(chat, at: 0)
        do { try store.save(chat) } catch { logger.error("Conversa não foi salva: \(error)") }
    }
}
