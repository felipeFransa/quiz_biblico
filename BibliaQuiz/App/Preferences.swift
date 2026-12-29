import SwiftUI

enum Preference {
    static let appearance = "appearance"
    static let accent = "accent"
    static let sounds = "sounds"
    static let haptics = "haptics"
    static let readerSize = "readerSize"
    static let lastBibleBook = "lastBibleBook"
    static let lastBibleChapter = "lastBibleChapter"

    static func isOn(_ key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? true
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "Automática"
        case .light: "Clara"
        case .dark: "Escura"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Cores liberadas conforme o nível, como os temas do app original.
enum Accent: String, CaseIterable, Identifiable {
    case green, parchment, night, temple, purple

    var id: Self { self }

    var title: String {
        switch self {
        case .green: "Oliveira"
        case .parchment: "Pergaminho Antigo"
        case .night: "Oração Noturna"
        case .temple: "Templo Dourado"
        case .purple: "Roxo Divino"
        }
    }

    var level: Int {
        switch self {
        case .green: 1
        case .parchment: 3
        case .night: 7
        case .temple: 15
        case .purple: 25
        }
    }

    var color: Color {
        switch self {
        case .green: Color(.accent)
        case .parchment: Color(.accentParchment)
        case .night: Color(.accentNight)
        case .temple: Color(.accentTemple)
        case .purple: Color(.accentPurple)
        }
    }
}
