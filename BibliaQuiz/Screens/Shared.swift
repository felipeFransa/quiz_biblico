import QuizCore
import SwiftUI

/// Superfície padrão de cartão usada em todo o app para manter unidade visual no claro e no escuro.
struct SurfaceCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var radius: CGFloat = 20
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(Color(.panel), in: .rect(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.08) : Color(.ink).opacity(0.06),
                        lineWidth: 1
                    )
            }
    }
}

struct SectionHeading: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(Color(.inkSoft))
            Spacer()
            if let detail {
                Text(detail)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color(.inkSoft))
            }
        }
        .padding(.horizontal, 4)
    }
}

struct LevelBar: View {
    let progress: PlayerProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Nível \(progress.level)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(progress.xpInLevel) / \(PlayerProgress.xpPerLevel) XP")
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color(.inkSoft))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.tint.opacity(0.16))
                    Capsule()
                        .fill(.tint)
                        .frame(width: max(progress.levelFraction > 0 ? 8 : 0, geo.size.width * progress.levelFraction))
                        .animation(.smooth(duration: 0.35), value: progress.levelFraction)
                }
            }
            .frame(height: 8)
        }
        .foregroundStyle(Color(.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Nível \(progress.level), \(progress.xpInLevel) de \(PlayerProgress.xpPerLevel) XP")
    }
}

struct StatTile: View {
    let symbol: String
    let value: String
    let label: String
    var tint: Color?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tint))
                Text(value)
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color(.ink))
            }
            Text(label)
                .font(.caption)
                .foregroundStyle(Color(.inkSoft))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.page).opacity(0.75), in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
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
