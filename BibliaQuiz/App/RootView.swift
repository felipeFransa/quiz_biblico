import SwiftUI

/// Barra de navegação do sistema, que no iOS 26 já é flutuante e em Liquid Glass.
struct RootView: View {
    @Environment(AppModel.self) private var model

    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { model.tab },
            set: { newTab in
                if newTab == .play, model.tab == .play, !model.chat.isEmpty {
                    model.startNewChat()
                }
                model.tab = newTab
            }
        )
    }

    var body: some View {
        @Bindable var model = model
        TabView(selection: tabSelection) {
            Tab("Jogar", systemImage: "bubble.left.and.text.bubble.right", value: .play) { ChatScreen() }
            Tab("Bíblia", systemImage: "book", value: .bible) { BibleScreen() }
            Tab("Conquistas", systemImage: "trophy", value: .achievements) { AchievementsScreen() }
            Tab("Ajustes", systemImage: "gearshape", value: .settings) { SettingsScreen() }
        }
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            // Durante a partida o capítulo abre por cima, para não perder o lugar na conversa.
            case .chapter(let reference): ChapterSheet(reference: reference)
            case .history: HistoryScreen()
            }
        }
    }
}
