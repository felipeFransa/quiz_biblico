import Foundation

extension String {
    /// Minúsculas, sem acentos nem pontuação, com espaços simples: "  Êxodo! " vira "exodo".
    var folded: String {
        let plain = folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
            .replacingOccurrences(of: "[ºª°]", with: "", options: .regularExpression)
        return plain
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
