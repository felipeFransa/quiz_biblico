import QuizCore
import SwiftUI

struct HistoryScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List(model.history) { conversation in
                Button { model.open(conversation) } label: { row(conversation) }
                    .swipeActions {
                        Button("Apagar", systemImage: "trash", role: .destructive) { model.delete(conversation) }
                    }
                    .contextMenu {
                        Button("Apagar", systemImage: "trash", role: .destructive) { model.delete(conversation) }
                    }
            }
            .overlay {
                if model.history.isEmpty {
                    ContentUnavailableView(
                        "Nenhuma partida ainda", systemImage: "clock.arrow.circlepath",
                        description: Text("Suas partidas ficam guardadas aqui para você continuar ou rever.")
                    )
                }
            }
            .navigationTitle("Partidas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ conversation: Conversation) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(conversation.title).lineLimit(1).foregroundStyle(Color(.ink))
                Text(detail(conversation)).font(.subheadline).foregroundStyle(Color(.inkSoft))
            }
            Spacer()
            if conversation.id == model.chat.id {
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func detail(_ conversation: Conversation) -> String {
        let date = conversation.updatedAt.formatted(.relative(presentation: .named))
        guard let quiz = conversation.quiz else { return date }
        return switch quiz.phase {
        case .awaitingAnswer, .awaitingNext: "Em andamento, \(date)"
        case .finished: "\(quiz.score) de \(quiz.questions.count) certas, \(date)"
        case .ended: "Encerrada, \(date)"
        }
    }
}
