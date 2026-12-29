import QuizCore
import SwiftUI

struct AchievementsScreen: View {
    @Environment(AppModel.self) private var model
    private let statColumns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    private var progress: PlayerProgress { model.player.progress }
    private var unlockedCount: Int { model.player.achievements.count }
    private var nextAccent: Accent? { Accent.allCases.first { $0.level > progress.level } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    heroCard
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeading(
                            title: "Conquistas",
                            detail: "\(unlockedCount) de \(Achievement.allCases.count)"
                        )
                        ForEach(Achievement.allCases) { item in
                            achievementCard(item, isUnlocked: model.player.achievements.contains(item))
                        }
                    }
                    if let nextAccent {
                        nextRewardCard(nextAccent)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(Color(.page), ignoresSafeAreaEdges: .all)
            .navigationTitle("Conquistas")
        }
    }

    private var heroCard: some View {
        let missing = PlayerProgress.xpPerLevel - progress.xpInLevel
        return SurfaceCard(radius: 24, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    levelRing
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nível \(progress.level)")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color(.ink))
                        Text("\(progress.xp) XP no total")
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Color(.inkSoft))
                        Text("Faltam \(missing) XP para o nível \(progress.level + 1)")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.tint)
                            .padding(.top, 2)
                    }
                    Spacer(minLength: 0)
                }

                LazyVGrid(columns: statColumns, spacing: 10) {
                    StatTile(
                        symbol: "flame.fill",
                        value: progress.streak.formatted(),
                        label: progress.streak == 1 ? "Dia seguido" : "Dias seguidos",
                        tint: Color(.ember)
                    )
                    StatTile(
                        symbol: "checkmark.seal.fill",
                        value: progress.completedQuizzes.formatted(),
                        label: progress.completedQuizzes == 1 ? "Partida concluída" : "Partidas concluídas"
                    )
                    StatTile(
                        symbol: "target",
                        value: progress.accuracy.formatted(.percent.precision(.fractionLength(0))),
                        label: "Aproveitamento"
                    )
                    StatTile(
                        symbol: "questionmark.circle.fill",
                        value: progress.answered.formatted(),
                        label: "Respondidas"
                    )
                }
            }
        }
    }

    private var levelRing: some View {
        ZStack {
            Circle().stroke(.tint.opacity(0.16), lineWidth: 7)
            Circle()
                .trim(from: 0, to: max(progress.levelFraction, 0.04))
                .stroke(.tint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth(duration: 0.4), value: progress.levelFraction)
            VStack(spacing: -2) {
                Text("\(progress.level)")
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color(.ink))
                Text("NÍVEL")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Color(.inkSoft))
            }
        }
        .frame(width: 68, height: 68)
        .accessibilityHidden(true)
    }

    private func achievementCard(_ item: Achievement, isUnlocked: Bool) -> some View {
        let current = isUnlocked ? item.target : item.current(progress)
        let fraction = item.target > 0 ? Double(current) / Double(item.target) : 0
        return SurfaceCard(radius: 20, padding: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(isUnlocked ? Color(.ember).opacity(0.16) : Color(.page).opacity(0.8))
                        .frame(width: 48, height: 48)
                    if isUnlocked {
                        Circle()
                            .strokeBorder(Color(.ember).opacity(0.35), lineWidth: 1.5)
                            .frame(width: 48, height: 48)
                    }
                    Image(systemName: item.symbol)
                        .symbolVariant(isUnlocked ? .fill : .none)
                        .font(.title3)
                        .foregroundStyle(isUnlocked ? Color(.ember) : Color(.inkSoft))
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(item.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color(.ink))
                        Spacer(minLength: 4)
                        if isUnlocked {
                            Label("Conquistada", systemImage: "checkmark.circle.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.tint)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.tint.opacity(0.12), in: .capsule)
                        } else if item.target > 1 {
                            Text("\(current)/\(item.target)")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Color(.inkSoft))
                        }
                    }

                    Text(item.detail)
                        .font(.subheadline)
                        .foregroundStyle(Color(.inkSoft))

                    if !isUnlocked, item.target > 1 {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.tint.opacity(0.14))
                                Capsule()
                                    .fill(.tint)
                                    .frame(width: max(fraction > 0 ? 6 : 0, geo.size.width * fraction))
                            }
                        }
                        .frame(height: 6)
                        .padding(.top, 2)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title). \(item.detail)")
        .accessibilityValue(isUnlocked ? "Conquistada" : "\(current) de \(item.target)")
    }

    private func nextRewardCard(_ accent: Accent) -> some View {
        Button { model.tab = .settings } label: {
            SurfaceCard(radius: 20, padding: 14) {
                HStack(spacing: 14) {
                    Circle()
                        .fill(accent.color)
                        .frame(width: 34, height: 34)
                        .overlay {
                            Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
                        }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Próxima cor: \(accent.title)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(.ink))
                        Text("Libera ao alcançar o nível \(accent.level)")
                            .font(.caption)
                            .foregroundStyle(Color(.inkSoft))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(.inkSoft))
                }
            }
        }
        .buttonStyle(.plain)
    }
}
