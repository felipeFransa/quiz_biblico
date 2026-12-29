import QuizCore
import SwiftUI

struct LevelBar: View {
    let progress: PlayerProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Nível \(progress.level)").fontWeight(.semibold)
                Spacer()
                Text("\(progress.xpInLevel) de \(PlayerProgress.xpPerLevel) XP")
                    .monospacedDigit()
                    .foregroundStyle(Color(.inkSoft))
            }
            .font(.subheadline)
            ProgressView(value: progress.levelFraction)
        }
        .foregroundStyle(Color(.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Nível \(progress.level), \(progress.xpInLevel) de \(PlayerProgress.xpPerLevel) XP")
    }
}

extension Topic {
    var symbol: String {
        switch self {
        case .oldTestament: "scroll"
        case .newTestament: "book"
        case .gospels: "book.pages"
        case .epistles: "envelope"
        case .acts: "sailboat"
        case .genesis: "globe.americas"
        case .exodus: "water.waves"
        case .psalms: "music.note"
        case .prophets: "megaphone"
        case .revelation: "sparkles"
        case .characters: "person.2"
        case .women: "figure.stand.dress"
        case .miracles: "hands.and.sparkles"
        case .parables: "leaf"
        case .geography: "map"
        case .chronology: "clock"
        }
    }
}

extension Achievement {
    var symbol: String {
        switch self {
        case .firstStep: "figure.walk"
        case .student: "book"
        case .scribe: "pencil.line"
        case .teacher: "checkmark.seal"
        case .faithful: "flame"
        case .perfect: "star"
        }
    }
}

struct CloseButton: ToolbarContent {
    @Environment(\.dismiss) private var dismiss

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) { dismiss() }
        }
    }
}
