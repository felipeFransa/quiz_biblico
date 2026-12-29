import Foundation

public struct BibleBook: Decodable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let chapters: [[String]]

    private enum CodingKeys: String, CodingKey {
        case id = "abbrev", name, chapters
    }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

public struct BibleReference: Codable, Hashable, Sendable {
    public var bookID: String
    public var chapter: Int
    /// `nil` quando a referência é ao capítulo inteiro.
    public var verses: ClosedRange<Int>?

    public init(bookID: String, chapter: Int, verses: ClosedRange<Int>? = nil) {
        self.bookID = bookID
        self.chapter = chapter
        self.verses = verses
    }
}

public struct Verse: Codable, Hashable, Identifiable, Sendable {
    public let number: Int
    public let text: String
    public var id: Int { number }
}

/// Trecho pronto para aparecer na conversa.
public struct Passage: Codable, Hashable, Sendable {
    public let reference: BibleReference
    public let title: String
    public let verses: [Verse]
    /// Verdadeiro quando há mais texto do que o mostrado.
    public let isExcerpt: Bool
}

public enum ReferenceLookup: Hashable, Sendable {
    case notAReference
    case found(BibleReference)
    case chapterOutOfRange(book: String, count: Int)
    case verseOutOfRange(chapterTitle: String, count: Int)
}

public struct Bible: Sendable {
    public static let oldTestamentCount = 39

    public let books: [BibleBook]
    private let indexByID: [String: Int]
    private let aliases: [String: String]

    public init(data: Data) throws {
        self.init(books: try JSONDecoder().decode([BibleBook].self, from: data))
    }

    init(books: [BibleBook]) {
        self.books = books
        indexByID = Dictionary(uniqueKeysWithValues: books.enumerated().map { ($1.id, $0) })

        var aliases = Self.extraAliases
        for book in books {
            aliases[Self.key(book.id)] = book.id
        }
        for book in books {
            aliases[Self.key(book.name)] = book.id
        }
        // Sem acento, "jo" é a abreviação de João; "Jó" é tratado em `book(named:)`.
        aliases["jo"] = "jo"
        self.aliases = aliases
    }

    public static func bundled() throws -> Bible {
        guard let url = Bundle.module.url(forResource: "bible", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Bible(data: Data(contentsOf: url))
    }

    public var oldTestament: ArraySlice<BibleBook> { books.prefix(Self.oldTestamentCount) }
    public var newTestament: ArraySlice<BibleBook> { books.dropFirst(Self.oldTestamentCount) }

    // MARK: Consulta

    public func book(_ id: String) -> BibleBook? {
        indexByID[id].map { books[$0] }
    }

    public func book(named name: String) -> BibleBook? {
        let trimmed = name.trimmingCharacters(in: .whitespaces).lowercased().precomposedStringWithCanonicalMapping
        if trimmed == "jó" { return book("jó") }
        return aliases[Self.key(name)].flatMap { book($0) }
    }

    /// Entende "João 3:16", "1 Co 13.4-7", "salmo 23" e abreviações comuns.
    public func lookup(_ text: String) -> ReferenceLookup {
        let pattern = /^\s*(.+?)\s*(\d+)(?:\s*[:.,\s]\s*(\d+)(?:\s*[-–]\s*(\d+))?)?\s*$/
        guard let match = text.wholeMatch(of: pattern),
              let book = book(named: String(match.1)),
              let chapter = Int(match.2) else { return .notAReference }

        guard book.chapters.indices.contains(chapter - 1) else {
            return .chapterOutOfRange(book: book.name, count: book.chapters.count)
        }
        guard let firstText = match.3, let first = Int(firstText) else {
            return .found(BibleReference(bookID: book.id, chapter: chapter))
        }
        let count = book.chapters[chapter - 1].count
        guard (1...count).contains(first) else {
            return .verseOutOfRange(chapterTitle: "\(book.name) \(chapter)", count: count)
        }
        let last = match.4.flatMap { Int($0) }.map { min(max($0, first), count) } ?? first
        return .found(BibleReference(bookID: book.id, chapter: chapter, verses: first...last))
    }

    public func reference(_ text: String) -> BibleReference? {
        if case .found(let reference) = lookup(text) { reference } else { nil }
    }

    public func verses(bookID: String, chapter: Int) -> [Verse] {
        guard let chapters = book(bookID)?.chapters, chapters.indices.contains(chapter - 1) else { return [] }
        return chapters[chapter - 1].enumerated().map { Verse(number: $0 + 1, text: $1) }
    }

    public func title(_ reference: BibleReference) -> String {
        let chapter = "\(book(reference.bookID)?.name ?? reference.bookID) \(reference.chapter)"
        guard let verses = reference.verses else { return chapter }
        return verses.count == 1
            ? "\(chapter):\(verses.lowerBound)"
            : "\(chapter):\(verses.lowerBound)-\(verses.upperBound)"
    }

    public func passage(_ reference: BibleReference, limit: Int = 3) -> Passage? {
        let chapter = verses(bookID: reference.bookID, chapter: reference.chapter)
        let selected = reference.verses.map { range in chapter.filter { range.contains($0.number) } } ?? chapter
        guard !selected.isEmpty else { return nil }
        return Passage(
            reference: reference,
            title: title(reference),
            verses: Array(selected.prefix(limit)),
            isExcerpt: selected.count > limit
        )
    }

    /// Capítulo vizinho, atravessando a fronteira entre livros.
    public func chapter(after reference: BibleReference, offset: Int) -> BibleReference? {
        guard let index = indexByID[reference.bookID] else { return nil }
        let target = reference.chapter + offset
        if books[index].chapters.indices.contains(target - 1) {
            return BibleReference(bookID: reference.bookID, chapter: target)
        }
        let neighbor = index + offset.signum()
        guard books.indices.contains(neighbor) else { return nil }
        let book = books[neighbor]
        return BibleReference(bookID: book.id, chapter: offset > 0 ? 1 : book.chapters.count)
    }

    // MARK: Nomes

    private static func key(_ name: String) -> String {
        var words = name.folded.split(separator: " ").map(String.init)
        if words.count > 1, let number = ["i": "1", "ii": "2", "iii": "3"][words[0]] {
            words[0] = number
        }
        return words.joined()
    }

    private static let extraAliases: [String: String] = [
        "gen": "gn", "exo": "ex", "lev": "lv", "num": "nm", "deut": "dt", "jos": "js", "jui": "jz", "juiz": "jz",
        "1re": "1rs", "2re": "2rs", "esd": "ed", "est": "et",
        "salmo": "sl", "sal": "sl", "prov": "pv", "ecl": "ec",
        "cantares": "ct", "cantico": "ct", "canticodoscanticos": "ct", "cant": "ct",
        "isa": "is", "jer": "jr", "lamentacoes": "lm", "lam": "lm", "eze": "ez", "dan": "dn",
        "mat": "mt", "mar": "mc", "mrc": "mc", "luc": "lc", "joa": "jo",
        "at": "atos", "atosdosapostolos": "atos", "rom": "rm", "1cor": "1co", "2cor": "2co",
        "gal": "gl", "efe": "ef", "fil": "fp", "col": "cl", "filemon": "fm", "heb": "hb", "tia": "tg",
        "1ped": "1pe", "2ped": "2pe", "apoc": "ap",
    ]
}
