import SwiftUI

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Preference.appearance) private var appearance = Appearance.system
    @AppStorage(Preference.accent) private var accent = Accent.green
    @AppStorage(Preference.sounds) private var sounds = true
    @AppStorage(Preference.haptics) private var haptics = true
    @State private var isConfirmingDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Aparência", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                    }
                }
                Section {
                    ForEach(Accent.allCases, content: accentRow)
                } header: {
                    Text("Cor do app")
                } footer: {
                    Text("Novas cores são liberadas conforme você sobe de nível.")
                }
                Section {
                    Toggle("Sons", isOn: $sounds)
                    Toggle("Vibração", isOn: $haptics)
                }
                Section {
                    Button("Apagar conversas", role: .destructive) { isConfirmingDelete = true }
                        .disabled(model.history.isEmpty)
                        .confirmationDialog("Apagar todas as conversas?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                            Button("Apagar conversas", role: .destructive) { model.deleteHistory() }
                        } message: {
                            Text("Seu nível, XP e conquistas continuam guardados.")
                        }
                } footer: {
                    Text("Texto bíblico: Almeida Corrigida Fiel. Tudo funciona sem internet.")
                }
            }
            .navigationTitle("Ajustes")
        }
    }

    private func accentRow(_ item: Accent) -> some View {
        let isUnlocked = model.player.progress.level >= item.level
        return Button { accent = item } label: {
            HStack(spacing: 12) {
                Circle().fill(item.color).frame(width: 24, height: 24)
                Text(item.title).foregroundStyle(isUnlocked ? Color(.ink) : Color(.inkSoft))
                Spacer()
                if !isUnlocked {
                    Label("Nível \(item.level)", systemImage: "lock")
                        .font(.subheadline)
                        .foregroundStyle(Color(.inkSoft))
                } else if accent == item {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 36 }
        .disabled(!isUnlocked)
        .accessibilityAddTraits(accent == item ? .isSelected : [])
    }
}
