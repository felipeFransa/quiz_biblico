import QuizCore
import SwiftUI

struct HistoryScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            Group {
                if model.history.isEmpty {
                    emptyState
                } else {
                    List(model.history) { conversation in
                        Button { model.open(conversation) } label: { row(conversation) }
                            .listRowBackground(Color(.panel))
                            .swipeActions {
                                Button("Apagar", systemImage: "trash", role: .destructive) { model.delete(conversation) }
                            }
                            .contextMenu {
                                Button("Apagar", systemImage: "trash", role: .destructive) { model.delete(conversation) }
                            }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.page), ignoresSafeAreaEdges: .all)
            .navigationTitle("Partidas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton() }
        }
        .presentationDetents([.medium, .large])
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(.tint.opacity(0.12))
                    .frame(width: 72, height: 72)
                Emblem(size: 46)
            }
            VStack(spacing: 6) {
                Text("Nenhuma partida ainda")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                Text("Suas partidas ficam guardadas aqui para você continuar ou rever quando quiser.")
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSoft))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
            Button {
                model.sheet = nil
                model.startNewChat()
                model.perform(.playMixed, title: Suggestion.play.title)
            } label: {
                Label("Jogar agora", systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(colorScheme == .dark ? Color(.page) : .white)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(.tint, in: .capsule)
            }
            .buttonStyle(.plain)
            .disabled(model.engine == nil)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ conversation: Conversation) -> some View {
        HStack(spacing: 12) {
            icon(for: conversation)
            VStack(alignment: .leading, spacing: 3) {
                Text(conversation.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                    .foregroundStyle(Color(.ink))
                Text(detail(conversation))
                    .font(.footnote)
                    .foregroundStyle(Color(.inkSoft))
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
            }
            Spacer(minLength: 8)
            statusBadge(for: conversation)
            if conversation.id == model.chat.id {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 3)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private func icon(for conversation: Conversation) -> some View {
        let (symbol, color): (String, Color?) = if let topic = conversation.quiz?.category {
            (topic.symbol, nil)
        } else if conversation.quiz != nil {
            ("sparkles", nil)
        } else if conversation.messages.contains(where: { if case .passage = $0.content { true } else { false } }) {
            ("sun.max.fill", Color(.ember))
        } else {
            ("chart.bar.fill", nil)
        }

        return Image(systemName: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tint))
            .frame(width: 36, height: 36)
            .background(
                color.map { AnyShapeStyle($0.opacity(0.14)) } ?? AnyShapeStyle(.tint.opacity(0.12)),
                in: .circle
            )
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func statusBadge(for conversation: Conversation) -> some View {
        if let quiz = conversation.quiz {
            switch quiz.phase {
            case .awaitingAnswer, .awaitingNext:
                Text("\(quiz.index + 1)/\(quiz.questions.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.tint.opacity(0.12), in: .capsule)
            case .finished:
                let isPerfect = quiz.score == quiz.questions.count && !quiz.questions.isEmpty
                HStack(spacing: 3) {
                    if isPerfect {
                        Image(systemName: "star.fill").font(.caption2)
                    }
                    Text("\(quiz.score)/\(quiz.questions.count)")
                        .monospacedDigit()
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(isPerfect ? AnyShapeStyle(Color(.ember)) : AnyShapeStyle(.tint))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    isPerfect ? AnyShapeStyle(Color(.ember).opacity(0.15)) : AnyShapeStyle(.tint.opacity(0.12)),
                    in: .capsule
                )
            case .ended:
                Text("Encerrada")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color(.inkSoft))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color(.page).opacity(0.75), in: .capsule)
            }
        }
    }

    private func detail(_ conversation: Conversation) -> String {
        let date = conversation.updatedAt.formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
        guard let quiz = conversation.quiz else { return date }
        return switch quiz.phase {
        case .awaitingAnswer, .awaitingNext: "Em andamento, \(date)"
        case .finished: "\(quiz.score) de \(quiz.questions.count) certas, \(date)"
        case .ended: "Encerrada, \(date)"
        }
    }
}
