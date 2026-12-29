import QuizCore
import SwiftUI

struct MessageRow: View {
    let message: ChatMessage
    let showsEmblem: Bool
    /// Quantas palavras já apareceram; `nil` quando a mensagem está completa.
    let words: Int?

    var body: some View {
        if case .user(let text) = message.content {
            Text(text)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.tint.opacity(0.14), in: .rect(cornerRadius: 20, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 56)
                .foregroundStyle(Color(.ink))
                .accessibilityLabel("Você: \(text)")
        } else {
            HStack(alignment: .top, spacing: 10) {
                Emblem(size: 24)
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
            Text(shown(text)).textSelection(.enabled)
        case .question(let card):
            QuestionView(card: card, text: shown(card.text), showsOptions: isComplete)
        case .feedback(let feedback):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(feedback.text)).textSelection(.enabled)
                if isComplete, let passage = feedback.passage {
                    PassageView(passage: passage).transition(.opacity)
                }
            }
        case .passage(let intro, let passage):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(intro))
                if isComplete { PassageView(passage: passage).transition(.opacity) }
            }
        case .categories(let text):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(text))
                if isComplete { TopicPicker().transition(.opacity) }
            }
        case .progress(let text):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(text))
                if isComplete { ProgressSummary().transition(.opacity) }
            }
        case .result(let text, let result):
            VStack(alignment: .leading, spacing: 14) {
                Text(shown(text))
                if isComplete { ResultView(result: result).transition(.opacity) }
            }
        }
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
                .accessibilityLabel("Pergunta \(card.number) de \(card.total). \(text)")
            if showsOptions {
                VStack(spacing: 8) {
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
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                marker.frame(width: 22)
                Text(card.options[index])
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(background, in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressedStyle())
        .disabled(!card.isOpen)
        .opacity(status == .other ? 0.55 : 1)
        .animation(.smooth(duration: 0.25), value: card)
        .accessibilityLabel("\(QuestionCard.letter(index)). \(card.options[index])")
        .accessibilityValue(value)
    }

    @ViewBuilder
    private var marker: some View {
        switch status {
        case .open, .other:
            Text(QuestionCard.letter(index)).fontWeight(.semibold).foregroundStyle(.tint)
        case .right:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(.right))
        case .wrong:
            Image(systemName: "xmark.circle.fill").foregroundStyle(Color(.wrong))
        }
    }

    private var background: Color {
        switch status {
        case .open, .other: Color(.panel)
        case .right: Color(.right).opacity(0.16)
        case .wrong: Color(.wrong).opacity(0.14)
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
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
        }
    }
}

/// Citação bíblica. É o único texto do app com serifa, para a Escritura ter voz própria.
struct PassageView: View {
    @Environment(AppModel.self) private var model
    let passage: Passage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            text
                .font(.system(.body, design: .serif))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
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
        }
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            Capsule().fill(.tint).frame(width: 3)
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

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(Topic.allCases) { topic in
                Button { model.perform(.play(topic), title: topic.title) } label: {
                    Label(topic.title, systemImage: topic.symbol)
                        .font(.subheadline.weight(.medium))
                        .labelIconToTitleSpacing(6)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(Color(.panel), in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct ProgressSummary: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let progress = model.player.progress
        VStack(alignment: .leading, spacing: 12) {
            LevelBar(progress: progress)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                row("Partidas concluídas", progress.completedQuizzes.formatted())
                row("Perguntas respondidas", progress.answered.formatted())
                row("Acertos", progress.accuracy.formatted(.percent.precision(.fractionLength(0))))
                row("Dias seguidos", progress.streak.formatted())
            }
            .font(.subheadline)
        }
        .padding(16)
        .background(Color(.panel), in: .rect(cornerRadius: 20, style: .continuous))
    }

    private func row(_ title: String, _ value: String) -> some View {
        GridRow {
            Text(title).foregroundStyle(Color(.inkSoft))
            Text(value).fontWeight(.semibold).monospacedDigit().gridColumnAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ResultView: View {
    let result: QuizResult

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                score
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(result.score) de \(result.total) certas").font(.title3.weight(.semibold))
                    Text("+\(result.xp) XP").fontWeight(.semibold).foregroundStyle(Color(.ember))
                }
            }
            .accessibilityElement(children: .combine)

            if result.leveledUp {
                Label("Você chegou ao nível \(result.level)", systemImage: "arrow.up.circle.fill")
            }
            ForEach(result.newAchievements) { item in
                Label("Conquista: \(item.title)", systemImage: item.symbol)
            }

            ShareLink(item: result.shareText) {
                Label("Compartilhar", systemImage: "square.and.arrow.up")
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Color(.page), in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Color(.panel), in: .rect(cornerRadius: 24, style: .continuous))
    }

    /// Uma partida perfeita completa o anel com a cor da chama.
    private var score: some View {
        ZStack {
            Circle().stroke(.tint.opacity(0.2), lineWidth: 6)
            Circle()
                .trim(from: 0, to: Double(result.percent) / 100)
                .stroke(result.isPerfect ? AnyShapeStyle(Color(.ember)) : AnyShapeStyle(.tint),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Emblem(size: 30)
        }
        .frame(width: 64, height: 64)
        .accessibilityHidden(true)
    }
}
