import Foundation

/// Guarda o progresso e as conversas em arquivos JSON, um por conversa.
public struct Store: Sendable {
    private let root: URL

    public init(root: URL) {
        self.root = root
    }

    public static func applicationSupport() -> Store {
        Store(root: URL.applicationSupportDirectory.appending(path: "BibliaQuiz"))
    }

    private var playerURL: URL { root.appending(path: "player.json") }
    private var conversationsURL: URL { root.appending(path: "conversations") }

    private func url(_ id: UUID) -> URL {
        conversationsURL.appending(path: "\(id.uuidString).json")
    }

    public func loadPlayer() -> Player {
        guard let data = try? Data(contentsOf: playerURL) else { return Player() }
        if let player = try? JSONDecoder().decode(Player.self, from: data) { return player }
        // Preserva o arquivo ilegível em vez de sobrescrevê-lo no próximo salvamento.
        let backup = root.appending(path: "player-ilegivel.json")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.moveItem(at: playerURL, to: backup)
        return Player()
    }

    public func save(_ player: Player) throws {
        try write(player, to: playerURL)
    }

    /// Mais recentes primeiro. Arquivos ilegíveis são ignorados.
    public func loadConversations() -> [Conversation] {
        let files = (try? FileManager.default.contentsOfDirectory(at: conversationsURL, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(Conversation.self, from: Data(contentsOf: $0)) }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    public func save(_ conversation: Conversation) throws {
        try write(conversation, to: url(conversation.id))
    }

    public func delete(_ id: UUID) throws {
        try FileManager.default.removeItem(at: url(id))
    }

    private func write(_ value: some Encodable, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
