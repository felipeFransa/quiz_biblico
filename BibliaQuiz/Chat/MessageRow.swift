import QuizCore
import SwiftUI

struct MessageRow: View {
    let message: ChatMessage
    let showsEmblem: Bool
    /// Quantas palavras já apareceram; `nil` quando a mensagem está completa.
    let words: Int?

    var body: some View {
        if case .user(let text) = message.content {
            let bubble = UnevenRoundedRectangle(
                topLeadingRadius: 20, bottomLeadingRadius: 20,
                bottomTrailingRadius: 6, topTrailingRadius: 20, style: .continuous
            )
            Text(text)
                .font(.body)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.tint.opacity(0.14), in: bubble)
                .overlay { bubble.strokeBorder(.tint.opacity(0.18), lineWidth: 1) }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 56)
                .foregroundStyle(Color(.ink))
                .accessibilityLabel("Você: \(text)")
        } else {
            HStack(alignment: .top, spacing: 10) {
                Emblem(size: 24)
                    .padding(.top, 1)
                    .opacity(showsEmblem ? 1 : 0)
                assistant
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Color(.ink))
        }
    }

    private var isComplete: Bool { words == nil }

    private func shown(_ text: String) -> String {
        guard let words else { return text }
        return text.split(separator: " ", maxSplits: words, omittingEmptySubsequences: false)
            .prefix(words)
            .joined(separator: " ")
    }

    @ViewBuilder
    private var assistant: some View {
        switch message.content {
        case .user:
            EmptyView()
        case .text(let text):
            Text(shown(text))
                .lineSpacing(2)
                .textSelection(.enabled)
        case .question(let card):
            QuestionView(card: card, text: shown(card.text), showsOptions: isComplete)
        case .feedback(let feedback):
            VStack(alignment: .leading, spacing: 12) {
                FeedbackBadge(isCorrect: feedback.isCorrect)
                Text(shown(feedback.text))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                if isComplete, let passage = feedback.passage {
                    PassageView(passage: passage).transition(.opacity)
                }
            }
        case .passage(let intro, let passage):
            VStack(alignment: .leading, spacing: 12) {
                Text(shown(intro))
                if isComplete { PassageView(passage: passage).transition(.opacity) }
            }
        case .categories(let text):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(text)).font(.headline)
                if isComplete { TopicPicker().transition(.opacity) }
            }
        case .progress(let text):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(text))
                if isComplete { ProgressSummary().transition(.opacity) }
            }
        case .result(let text, let result):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(text)).font(.headline)
                if isComplete { ResultView(result: result).transition(.opacity) }
            }
        }
    }
}

private struct FeedbackBadge: View {
    let isCorrect: Bool

    var body: some View {
        let color = isCorrect ? Color(.right) : Color(.wrong)
        Label(isCorrect ? "Correta" : "Incorreta", systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.14), in: .capsule)
    }
}

private struct QuestionView: View {
    @Environment(AppModel.self) private var model
    let card: QuestionCard
    let text: String
    let showsOptions: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(text)
                .font(.title3.weight(.semibold))
                .lineSpacing(2)
                .accessibilityLabel("Pergunta \(card.number) de \(card.total). \(text)")
            if showsOptions {
                VStack(spacing: 10) {
                    ForEach(card.options.indices, id: \.self) { index in
                        OptionRow(card: card, index: index) {
                            model.perform(.answer(index), title: card.options[index])
                        }
                    }
                }
                .transition(.opacity)
            }
        }
    }
}

private struct OptionRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let card: QuestionCard
    let index: Int
    let action: () -> Void

    private enum Status { case open, right, wrong, other }

    private var status: Status {
        if card.isOpen { return .open }
        guard let selected = card.selected else { return .other }
        if index == card.answer { return .right }
        return index == selected ? .wrong : .other
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                marker
                Text(card.options[index])
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(background, in: shape)
            .overlay { shape.strokeBorder(borderColor, lineWidth: status == .right || status == .wrong ? 1.5 : 1) }
            .contentShape(shape)
        }
        .buttonStyle(PressedStyle())
        .disabled(!card.isOpen)
        .opacity(status == .other ? 0.52 : 1)
        .animation(.smooth(duration: 0.25), value: card)
        .accessibilityLabel("\(QuestionCard.letter(index)). \(card.options[index])")
        .accessibilityValue(value)
    }

    @ViewBuilder
    private var marker: some View {
        switch status {
        case .open, .other:
            Text(QuestionCard.letter(index))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.tint)
                .frame(width: 28, height: 28)
                .background(.tint.opacity(0.12), in: .circle)
        case .right:
            Image(systemName: "checkmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(colorScheme == .dark ? Color(.page) : .white)
                .frame(width: 28, height: 28)
                .background(Color(.right), in: .circle)
        case .wrong:
            Image(systemName: "xmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(colorScheme == .dark ? Color(.page) : .white)
                .frame(width: 28, height: 28)
                .background(Color(.wrong), in: .circle)
        }
    }

    private var background: Color {
        switch status {
        case .open, .other: Color(.panel)
        case .right: Color(.right).opacity(0.15)
        case .wrong: Color(.wrong).opacity(0.13)
        }
    }

    private var borderColor: Color {
        switch status {
        case .open, .other:
            colorScheme == .dark ? Color.white.opacity(0.08) : Color(.ink).opacity(0.06)
        case .right:
            Color(.right).opacity(0.45)
        case .wrong:
            Color(.wrong).opacity(0.45)
        }
    }

    private var value: String {
        switch status {
        case .open, .other: ""
        case .right: card.selected == index ? "Sua resposta, correta" : "Resposta correta"
        case .wrong: "Sua resposta, errada"
        }
    }

    private struct PressedStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.985 : 1)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
        }
    }
}

/// Citação bíblica. É o único texto do app com serifa, para a Escritura ter voz própria.
struct PassageView: View {
    @Environment(AppModel.self) private var model
    let passage: Passage

    private var shareText: String {
        let body = passage.verses.map(\.text).joined(separator: " ")
        return "“\(body)” — \(passage.title)"
    }

    var body: some View {
        SurfaceCard(radius: 18, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                text
                    .font(.system(.body, design: .serif))
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Capsule().fill(.tint).frame(width: 3)
                    }
                HStack(spacing: 8) {
                    Button { model.sheet = .chapter(passage.reference) } label: {
                        HStack(spacing: 4) {
                            Text(passage.title).fontWeight(.semibold)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                        }
                        .font(.subheadline)
                        .foregroundStyle(.tint)
                        .frame(minHeight: 32)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Abre o capítulo na Bíblia")
                    Spacer()
                    ShareLink(item: shareText) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline)
                            .foregroundStyle(Color(.inkSoft))
                            .frame(width: 32, height: 32)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Compartilhar \(passage.title)")
                }
            }
        }
    }

    private var text: Text {
        let showsNumbers = passage.verses.count > 1 || passage.isExcerpt
        var result = Text(verbatim: "")
        for verse in passage.verses {
            let number = Text(verbatim: "\(verse.number) ").font(.caption).foregroundStyle(Color(.inkSoft))
            result = showsNumbers ? Text("\(result)\(number)\(verse.text) ") : Text(verse.text)
        }
        return passage.isExcerpt ? Text("\(result)…") : result
    }
}

private struct TopicPicker: View {
    @Environment(AppModel.self) private var model
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    private func subjectCount(for topic: Topic) -> Int {
        guard let bank = model.engine?.bank else { return 0 }
        return Set(bank.questions.filter { $0.category == topic }.map { $0.group ?? $0.id }).count
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Topic.allCases) { topic in
                let count = subjectCount(for: topic)
                Button { model.perform(.play(topic), title: topic.title) } label: {
                    SurfaceCard(radius: 16, padding: 12) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Image(systemName: topic.symbol)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.tint)
                                    .frame(width: 30, height: 30)
                                    .background(.tint.opacity(0.12), in: .circle)
                                Spacer()
                                if count > 0 {
                                    Text(count, format: .number)
                                        .font(.caption2.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(Color(.inkSoft))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color(.page).opacity(0.8), in: .capsule)
                                }
                            }
                            Text(topic.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color(.ink))
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 74, maxHeight: .infinity, alignment: .topLeading)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(topic.title)
                .accessibilityValue(count > 0 ? "\(count) perguntas" : "")
            }
        }
    }
}

private struct ProgressSummary: View {
    @Environment(AppModel.self) private var model
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        let progress = model.player.progress
        SurfaceCard(radius: 22, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                LevelBar(progress: progress)
                LazyVGrid(columns: columns, spacing: 10) {
                    StatTile(symbol: "checkmark.seal", value: progress.completedQuizzes.formatted(), label: "Partidas")
                    StatTile(symbol: "questionmark.circle", value: progress.answered.formatted(), label: "Perguntas")
                    StatTile(
                        symbol: "target",
                        value: progress.accuracy.formatted(.percent.precision(.fractionLength(0))),
                        label: "Acertos"
                    )
                    StatTile(
                        symbol: "flame.fill",
                        value: progress.streak.formatted(),
                        label: progress.streak == 1 ? "Dia seguido" : "Dias seguidos",
                        tint: Color(.ember)
                    )
                }
            }
        }
    }
}

private struct ResultView: View {
    @Environment(\.colorScheme) private var colorScheme
    let result: QuizResult

    var body: some View {
        SurfaceCard(radius: 24, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    scoreRing
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(result.score) de \(result.total) certas")
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                        Text(result.category?.title ?? "Todos os temas")
                            .font(.subheadline)
                            .foregroundStyle(Color(.inkSoft))
                        HStack(spacing: 6) {
                            Label("+\(result.xp) XP", systemImage: "sparkles")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color(.ember))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color(.ember).opacity(0.14), in: .capsule)
                            if result.isPerfect {
                                Label("Perfeita", systemImage: "star.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color(.ember))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color(.ember).opacity(0.14), in: .capsule)
                            }
                        }
                        .padding(.top, 2)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)

                if result.leveledUp {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.up.circle.fill")
                            .foregroundStyle(.tint)
                        Text("Você chegou ao nível \(result.level)!")
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(.tint.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
                }

                if !result.newAchievements.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Conquistas desbloqueadas")
                            .font(.caption.weight(.semibold))
                            .textCase(.uppercase)
                            .tracking(0.5)
                            .foregroundStyle(Color(.inkSoft))
                        ForEach(result.newAchievements) { item in
                            HStack(spacing: 10) {
                                Image(systemName: item.symbol)
                                    .symbolVariant(.fill)
                                    .font(.subheadline)
                                    .foregroundStyle(Color(.ember))
                                    .frame(width: 28, height: 28)
                                    .background(Color(.ember).opacity(0.14), in: .circle)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title).font(.subheadline.weight(.semibold))
                                    Text(item.detail).font(.caption).foregroundStyle(Color(.inkSoft))
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color(.page).opacity(0.75), in: .rect(cornerRadius: 14, style: .continuous))
                        }
                    }
                }

                ShareLink(item: result.shareText) {
                    Label("Compartilhar", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color(.page), in: .capsule)
                        .overlay {
                            Capsule().strokeBorder(
                                colorScheme == .dark ? Color.white.opacity(0.1) : Color(.ink).opacity(0.08),
                                lineWidth: 1
                            )
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Uma partida perfeita completa o anel com a cor da chama.
    private var scoreRing: some View {
        ZStack {
            Circle().stroke(.tint.opacity(0.16), lineWidth: 7)
            Circle()
                .trim(from: 0, to: Double(result.percent) / 100)
                .stroke(
                    result.isPerfect ? AnyShapeStyle(Color(.ember)) : AnyShapeStyle(.tint),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text("\(result.percent)%")
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color(.ink))
        }
        .frame(width: 72, height: 72)
        .accessibilityHidden(true)
    }
}
