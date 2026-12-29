import QuizCore
import SwiftUI

/// Respostas prontas da pessoa, logo acima da barra de navegação.
struct QuickReplies: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if !model.suggestions.isEmpty {
            GlassEffectContainer(spacing: 8) {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(model.suggestions) { SuggestionButton(suggestion: $0) }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
            .padding(.vertical, 8)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            .animation(.smooth(duration: 0.25), value: model.suggestions)
        }
    }
}

struct SuggestionButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    let suggestion: Suggestion

    /// A ação principal usa a cor cheia; as outras, vidro.
    private var isPrimary: Bool { [.next, .playMixed, .playAgain].contains(suggestion.action) }

    var body: some View {
        if isPrimary {
            button
                // Os tons do modo escuro são claros, então o texto sobre eles escurece.
                .foregroundStyle(colorScheme == .dark ? Color(.page) : .white)
                .background(.tint, in: .capsule)
        } else {
            button
                .foregroundStyle(Color(.ink))
                .glassEffect(.regular.interactive(), in: .capsule)
        }
    }

    private var button: some View {
        Button { model.perform(suggestion.action, title: suggestion.title) } label: {
            Label(suggestion.title, systemImage: suggestion.symbol)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 15)
                .frame(minHeight: 44)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
