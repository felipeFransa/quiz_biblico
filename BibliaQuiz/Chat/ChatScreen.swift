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
                .safeAreaInset(edge: .top, spacing: 0) {
                    if let quiz = model.chat.quiz, quiz.isActive {
                        QuizProgressBar(current: quiz.index + 1, total: quiz.questions.count)
                    }
                }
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
                        HStack(spacing: 10) {
                            Emblem(size: 24, isActive: true)
                            Text("Pensando…")
                                .font(.subheadline)
                                .foregroundStyle(Color(.inkSoft))
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Preparando resposta")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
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
        if model.chat.isEmpty {
            ToolbarItem(placement: .topBarLeading) {
                Button("Partidas", systemImage: "clock.arrow.circlepath") { model.sheet = .history }
            }
        } else {
            ToolbarItem(placement: .topBarLeading) {
                Button("Início", systemImage: "chevron.left") { model.startNewChat() }
                    .accessibilityHint("Volta para a tela inicial")
            }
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
                        .monospacedDigit()
                        .foregroundStyle(Color(.ink))
                }
                .accessibilityLabel(streak == 1 ? "1 dia seguido" : "\(streak) dias seguidos")
                .accessibilityHint("Abre as conquistas")
            }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Partidas", systemImage: "clock.arrow.circlepath") { model.sheet = .history }
            }
        }
    }
}

private struct QuizProgressBar: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...max(total, 1), id: \.self) { step in
                Capsule()
                    .fill(step <= current ? AnyShapeStyle(.tint) : AnyShapeStyle(.tint.opacity(0.16)))
                    .frame(height: 3.5)
                    .animation(.smooth(duration: 0.3), value: current)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(Color(.page).opacity(0.94))
        .accessibilityHidden(true)
    }
}

private struct Welcome: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    private var activeMatch: Conversation? {
        model.history.first { $0.quiz?.isActive == true }
    }

    private var dailyPassage: Passage? {
        model.engine?.verseOfDay(on: .now)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hero
                primaryAction
                secondaryActions
                if let passage = dailyPassage {
                    dailyVerseCard(passage)
                }
            }
            .foregroundStyle(Color(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(.tint.opacity(colorScheme == .dark ? 0.18 : 0.1))
                        .frame(width: 68, height: 68)
                    Emblem(size: 46, isActive: model.engine == nil)
                }
                Spacer()
                levelPill
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.largeTitle.weight(.bold))
                Text("O que você quer descobrir na Bíblia hoje?")
                    .font(.body)
                    .foregroundStyle(Color(.inkSoft))
            }
        }
    }

    private var levelPill: some View {
        let progress = model.player.progress
        return Button { model.tab = .achievements } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
                Text("Nível \(progress.level)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                Text("• \(progress.xp) XP")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color(.inkSoft))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.panel), in: .capsule)
            .overlay {
                Capsule().strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.08) : Color(.ink).opacity(0.06),
                    lineWidth: 1
                )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Nível \(progress.level), \(progress.xp) XP")
        .accessibilityHint("Abre suas conquistas")
    }

    private var primaryAction: some View {
        Button {
            model.perform(.playMixed, title: Suggestion.play.title)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((colorScheme == .dark ? Color(.page) : Color.white).opacity(0.2))
                        .frame(width: 44, height: 44)
                    Image(systemName: "play.fill")
                        .font(.body.weight(.semibold))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Jogar agora")
                        .font(.headline)
                    Text("10 perguntas • Todos os temas")
                        .font(.subheadline)
                        .opacity(0.84)
                }
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.body.weight(.semibold))
            }
            .foregroundStyle(colorScheme == .dark ? Color(.page) : .white)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(.tint, in: .rect(cornerRadius: 22, style: .continuous))
            .contentShape(.rect(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(model.engine == nil)
        .accessibilityLabel("Jogar agora")
        .accessibilityHint("Inicia uma partida com 10 perguntas de todos os temas")
    }

    private var secondaryActions: some View {
        HStack(spacing: 12) {
            actionTile(
                title: "Escolher tema",
                subtitle: "\(Topic.allCases.count) temas",
                symbol: "square.grid.2x2"
            ) {
                model.perform(.chooseCategory, title: Suggestion.categories.title)
            }
            .disabled(model.engine == nil)

            if let match = activeMatch, let quiz = match.quiz {
                actionTile(
                    title: "Continuar",
                    subtitle: "\(match.title) • \(quiz.index + 1)/\(quiz.questions.count)",
                    symbol: "arrow.uturn.forward",
                    badgeColor: Color(.ember)
                ) {
                    model.open(match)
                }
            } else {
                actionTile(
                    title: "Ler a Bíblia",
                    subtitle: "66 livros offline",
                    symbol: "book.closed"
                ) {
                    model.tab = .bible
                }
            }
        }
    }

    private func actionTile(
        title: String,
        subtitle: String,
        symbol: String,
        badgeColor: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            SurfaceCard(radius: 20, padding: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill((badgeColor.map { AnyShapeStyle($0.opacity(0.14)) }) ?? AnyShapeStyle(.tint.opacity(0.14)))
                            .frame(width: 36, height: 36)
                        Image(systemName: symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(badgeColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tint))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.ink))
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Color(.inkSoft))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(subtitle)
    }

    private func dailyVerseCard(_ passage: Passage) -> some View {
        let verseText = passage.verses.map(\.text).joined(separator: " ")
        return SurfaceCard(radius: 22, padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Versículo do dia", systemImage: "sun.max.fill")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .tracking(0.5)
                        .foregroundStyle(Color(.ember))
                    Spacer()
                    ShareLink(item: "“\(verseText)” — \(passage.title)") {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline)
                            .foregroundStyle(Color(.inkSoft))
                            .frame(width: 32, height: 32)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Compartilhar versículo do dia")
                }

                Text(verseText)
                    .font(.system(.body, design: .serif))
                    .lineSpacing(5)
                    .foregroundStyle(Color(.ink))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Capsule().fill(.tint).frame(width: 3)
                    }

                Button { model.sheet = .chapter(passage.reference) } label: {
                    HStack(spacing: 4) {
                        Text(passage.title)
                            .fontWeight(.semibold)
                        Text("• Ler capítulo")
                            .foregroundStyle(Color(.inkSoft))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                    .padding(.top, 2)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ler \(passage.title) na Bíblia")
            }
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Bom dia"
        case 12..<18: "Boa tarde"
        default: "Boa noite"
        }
    }
}
