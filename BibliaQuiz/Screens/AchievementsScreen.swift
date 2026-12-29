import QuizCore
import SwiftUI

struct AchievementsScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                Section { LevelBar(progress: model.player.progress).padding(.vertical, 6) }
                Section {
                    ForEach(Achievement.allCases) { item in
                        row(item, isUnlocked: model.player.achievements.contains(item))
                    }
                }
            }
            .navigationTitle("Conquistas")
        }
    }

    private func row(_ item: Achievement, isUnlocked: Bool) -> some View {
        let current = isUnlocked ? item.target : item.current(model.player.progress)
        return HStack(spacing: 14) {
            Image(systemName: item.symbol)
                .symbolVariant(isUnlocked ? .fill : .none)
                .font(.title2)
                .foregroundStyle(isUnlocked ? Color(.ember) : Color(.inkSoft))
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).fontWeight(.semibold)
                Text(item.detail).font(.subheadline).foregroundStyle(Color(.inkSoft))
                if !isUnlocked, item.target > 1 {
                    ProgressView(value: Double(current), total: Double(item.target)) {
                        EmptyView()
                    } currentValueLabel: {
                        Text("\(current) de \(item.target)")
                    }
                }
            }
            Spacer(minLength: 0)
            if isUnlocked {
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title). \(item.detail)")
        .accessibilityValue(isUnlocked ? "Conquistada" : "\(current) de \(item.target)")
    }
}
