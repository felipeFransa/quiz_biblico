import QuizCore
import SwiftUI

struct ChatScreen: View {
    @Environment(AppModel.self) private var model
    /// Acompanha o texto novo até a pessoa rolar por conta própria.
    @State private var followsText = true
    @State private var visibleHeight = 0.0
    @State private var lastMessageHeight = 0.0

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.page), ignoresSafeAreaEdges: .all)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
                .onChange(of: model.chat.id) {
                    followsText = true
                    lastMessageHeight = 0
                }
        }
        .sensoryFeedback(trigger: model.cue?.count) { _, _ in
            guard Preference.isOn(Preference.haptics), let cue = model.cue else { return nil }
            return cue.kind == .wrong ? .error : .success
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.loadFailed {
            ContentUnavailableView {
                Label("As perguntas não carregaram", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Feche o app e abra de novo. Se continuar assim, reinstale o app.")
            } actions: {
                Button("Tentar de novo") { Task { await model.load() } }
                    .buttonStyle(.glassProminent)
            }
        } else if model.chat.isEmpty {
            Welcome()
        } else {
            messages
                .safeAreaBar(edge: .bottom) { QuickReplies() }
        }
    }

    private var messages: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let visible = model.visibleMessages
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, message in
                        MessageRow(
                            message: message,
                            showsEmblem: index == 0 || visible[index - 1].isFromUser,
                            words: model.streaming.flatMap { $0.id == message.id ? $0.words : nil }
                        )
                        .onGeometryChange(for: Double.self) { $0.size.height } action: { height in
                            if message.id == model.visibleMessages.last?.id { lastMessageHeight = height }
                        }
                    }
                    if model.isThinking {
                        Emblem(size: 24, isActive: true)
                            .accessibilityLabel("Preparando resposta")
                            .accessibilityHidden(false)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .id(Self.contentID)
            }
            .defaultScrollAnchor(.top, for: .alignment)
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .onScrollGeometryChange(for: Double.self) {
                $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom
            } action: { _, height in
                visibleHeight = height
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { followsText = false }
            }
            .onChange(of: model.chat.messages.count) {
                followsText = true
                scrollToEnd(proxy)
            }
            .onChange(of: model.streaming?.words) {
                if followsText { proxy.scrollTo(Self.contentID, anchor: .bottom) }
            }
            .task(id: model.isRevealing) {
                // Espera as alternativas e as sugestões ocuparem o espaço delas.
                guard !model.isRevealing, followsText else { return }
                try? await Task.sleep(for: .milliseconds(80))
                if !Task.isCancelled { showLastMessage(proxy) }
            }
        }
        .id(model.chat.id)
    }

    private static let contentID = "conversa"

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(Self.contentID, anchor: .bottom) }
    }

    /// Uma mensagem mais alta que a tela, comum com letra grande, aparece a partir do começo.
    private func showLastMessage(_ proxy: ScrollViewProxy) {
        guard lastMessageHeight > visibleHeight, let last = model.visibleMessages.last else {
            return scrollToEnd(proxy)
        }
        withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(last.id, anchor: .top) }
    }

    private var title: String {
        model.chat.isEmpty ? "Bíblia Quiz" : model.chat.title
    }

    private var subtitle: String? {
        guard let quiz = model.chat.quiz, quiz.isActive else { return nil }
        return "Pergunta \(quiz.index + 1) de \(quiz.questions.count)"
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Partidas", systemImage: "clock.arrow.circlepath") { model.sheet = .history }
        }
        ToolbarItem(placement: .principal) {
            VStack(spacing: 1) {
                Text(title).font(.headline).lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Color(.inkSoft))
                }
            }
            .foregroundStyle(Color(.ink))
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
        if model.chat.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                let streak = model.player.progress.streak
                Button { model.tab = .achievements } label: {
                    Text("\(Text(Image(systemName: "flame.fill")).foregroundStyle(Color(.ember))) \(streak)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.ink))
                }
                .accessibilityLabel(streak == 1 ? "1 dia seguido" : "\(streak) dias seguidos")
                .accessibilityHint("Abre as conquistas")
            }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Nova conversa", systemImage: "square.and.pencil") { model.startNewChat() }
            }
        }
    }
}

private struct Welcome: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Emblem(size: 72, isActive: model.engine == nil)
                VStack(alignment: .leading, spacing: 6) {
                    Text(greeting)
                        .font(.largeTitle.weight(.semibold))
                    Text("O que você quer descobrir na Bíblia hoje?")
                        .font(.title3)
                        .foregroundStyle(Color(.inkSoft))
                }
                GlassEffectContainer(spacing: 10) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(model.suggestions) { SuggestionButton(suggestion: $0) }
                    }
                }
                .padding(.top, 12)
            }
            .foregroundStyle(Color(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 72)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Bom dia"
        case 12..<18: "Boa tarde"
        default: "Boa noite"
        }
    }
}
