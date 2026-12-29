import SwiftUI

@main
struct BibliaQuizApp: App {
    @State private var model = AppModel()
    @AppStorage(Preference.appearance) private var appearance = Appearance.system
    @AppStorage(Preference.accent) private var accent = Accent.green
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(accent.color)
                .preferredColorScheme(appearance.colorScheme)
                .task { await model.load() }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active { model.registerVisit() }
                }
        }
    }
}
