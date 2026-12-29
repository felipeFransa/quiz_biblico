import SwiftUI

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Preference.appearance) private var appearance = Appearance.system
    @AppStorage(Preference.accent) private var accent = Accent.green
    @AppStorage(Preference.sounds) private var sounds = true
    @AppStorage(Preference.haptics) private var haptics = true
    @State private var isConfirmingDelete = false

    private var unlockedAccents: Int {
        Accent.allCases.count(where: { model.player.progress.level >= $0.level })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    appearanceSection
                    accentSection
                    experienceSection
                    dataSection
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(Color(.page), ignoresSafeAreaEdges: .all)
            .navigationTitle("Ajustes")
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Aparência")
            Picker("Aparência", selection: $appearance) {
                ForEach(Appearance.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var accentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Cor do app", detail: "\(unlockedAccents) de \(Accent.allCases.count)")
            SurfaceCard(radius: 20, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(Accent.allCases.enumerated()), id: \.element.id) { index, item in
                        accentRow(item)
                        if index < Accent.allCases.count - 1 {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
            }
            Text("Novas cores são liberadas conforme você sobe de nível.")
                .font(.footnote)
                .foregroundStyle(Color(.inkSoft))
                .padding(.horizontal, 4)
        }
    }

    private func accentRow(_ item: Accent) -> some View {
        let isUnlocked = model.player.progress.level >= item.level
        let isSelected = accent == item
        return Button {
            if isUnlocked { accent = item }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    if isSelected {
                        Circle()
                            .strokeBorder(item.color, lineWidth: 2)
                            .frame(width: 32, height: 32)
                    }
                    Circle()
                        .fill(item.color)
                        .frame(width: 24, height: 24)
                }
                .frame(width: 32, height: 32)

                Text(item.title)
                    .font(.body.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isUnlocked ? Color(.ink) : Color(.inkSoft))

                Spacer()

                if !isUnlocked {
                    Label("Nível \(item.level)", systemImage: "lock.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(.inkSoft))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color(.page).opacity(0.75), in: .capsule)
                } else if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.tint)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isUnlocked ? "" : "Libera no nível \(item.level)")
    }

    private var experienceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Experiência")
            SurfaceCard(radius: 20, padding: 0) {
                VStack(spacing: 0) {
                    toggleRow(title: "Sons", symbol: "speaker.wave.2.fill", isOn: $sounds)
                    Divider().padding(.leading, 56)
                    toggleRow(title: "Vibração", symbol: "iphone.radiowaves.left.and.right", isOn: $haptics)
                }
            }
        }
    }

    private func toggleRow(title: String, symbol: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 32, height: 32)
                    .background(.tint.opacity(0.12), in: .rect(cornerRadius: 9, style: .continuous))
                Text(title)
                    .foregroundStyle(Color(.ink))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Dados")
            SurfaceCard(radius: 20, padding: 0) {
                Button(role: .destructive) { isConfirmingDelete = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "trash.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(model.history.isEmpty ? Color(.inkSoft) : Color(.wrong))
                            .frame(width: 32, height: 32)
                            .background(
                                (model.history.isEmpty ? Color(.inkSoft) : Color(.wrong)).opacity(0.12),
                                in: .rect(cornerRadius: 9, style: .continuous)
                            )
                        Text("Apagar conversas")
                            .foregroundStyle(model.history.isEmpty ? Color(.inkSoft) : Color(.wrong))
                        Spacer()
                        if !model.history.isEmpty {
                            Text("\(model.history.count)")
                                .font(.footnote.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(Color(.inkSoft))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(model.history.isEmpty)
                .confirmationDialog("Apagar todas as conversas?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                    Button("Apagar conversas", role: .destructive) { model.deleteHistory() }
                } message: {
                    Text("Seu nível, XP e conquistas continuam guardados.")
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Emblem(size: 26)
                .padding(.bottom, 2)
            Text("Bíblia Quiz")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.ink))
            Text("1.033 perguntas • 66 livros • 100% offline")
                .font(.caption)
                .foregroundStyle(Color(.inkSoft))
            Text("Texto bíblico: Almeida Corrigida Fiel")
                .font(.caption)
                .foregroundStyle(Color(.inkSoft))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
