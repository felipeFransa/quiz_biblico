import QuizCore
import SwiftUI

private enum Route: Hashable {
    case book(BibleBook)
    case chapter(BibleReference)
}

struct BibleScreen: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    var body: some View {
        NavigationStack {
            Group {
                if let bible = model.engine?.bible {
                    books(bible)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Bíblia")
            .navigationDestination(for: Route.self) { route in
                if let bible = model.engine?.bible {
                    switch route {
                    case .book(let book): ChapterGrid(book: book)
                    case .chapter(let reference): Reader(bible: bible, start: reference)
                    }
                }
            }
        }
    }

    private func books(_ bible: Bible) -> some View {
        List {
            if query.isEmpty {
                Section("Antigo Testamento") { rows(bible.oldTestament) }
                Section("Novo Testamento") { rows(bible.newTestament) }
            } else {
                if let reference = bible.reference(query) {
                    NavigationLink(value: Route.chapter(reference)) {
                        Label(bible.title(reference), systemImage: "text.book.closed")
                    }
                }
                rows(bible.books.filter { $0.name.localizedStandardContains(query) })
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Livro ou referência, como João 3:16")
        .autocorrectionDisabled()
        .overlay {
            if !query.isEmpty, bible.reference(query) == nil,
               !bible.books.contains(where: { $0.name.localizedStandardContains(query) }) {
                ContentUnavailableView(
                    "Nenhum livro encontrado", systemImage: "magnifyingglass",
                    description: Text("Procure pelo nome do livro ou por uma referência, como “Salmos 23”.")
                )
            }
        }
    }

    private func rows(_ books: some RandomAccessCollection<BibleBook>) -> some View {
        ForEach(books) { book in
            NavigationLink(value: Route.book(book)) {
                LabeledContent(book.name, value: book.chapters.count.formatted())
            }
            .accessibilityLabel("\(book.name), \(book.chapters.count) capítulos")
        }
    }
}

/// Capítulo aberto a partir da conversa; fechar volta direto para ela.
struct ChapterSheet: View {
    @Environment(AppModel.self) private var model
    let reference: BibleReference

    var body: some View {
        NavigationStack {
            if let bible = model.engine?.bible {
                Reader(bible: bible, start: reference)
                    .toolbar { CloseButton() }
            }
        }
    }
}

private struct ChapterGrid: View {
    let book: BibleBook

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 10)], spacing: 10) {
                ForEach(1...book.chapters.count, id: \.self) { chapter in
                    NavigationLink(value: Route.chapter(BibleReference(bookID: book.id, chapter: chapter))) {
                        Text(chapter, format: .number)
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color(.panel), in: .rect(cornerRadius: 14, style: .continuous))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Capítulo \(chapter)")
                }
            }
            .padding(16)
        }
        .foregroundStyle(Color(.ink))
        .navigationTitle(book.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct Reader: View {
    let bible: Bible
    @State private var reference: BibleReference
    @AppStorage(Preference.readerSize) private var size = 19.0
    @ScaledMetric(relativeTo: .body) private var scale = 1.0

    init(bible: Bible, start: BibleReference) {
        self.bible = bible
        _reference = State(initialValue: start)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(bible.verses(bookID: reference.bookID, chapter: reference.chapter)) { verse in
                        row(verse).id(verse.number)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 16)
            }
            .id(BibleReference(bookID: reference.bookID, chapter: reference.chapter))
            .task(id: reference) {
                if let first = reference.verses?.lowerBound, first > 1 {
                    proxy.scrollTo(first, anchor: .center)
                }
            }
        }
        .background(Color(.page), ignoresSafeAreaEdges: .all)
        .navigationTitle(bible.title(BibleReference(bookID: reference.bookID, chapter: reference.chapter)))
        .navigationBarTitleDisplayMode(.inline)
        // Os botões de capítulo ocupam o lugar da barra de navegação do app.
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Tamanho do texto", systemImage: "textformat.size") {
                    Button("Aumentar", systemImage: "plus") { size = min(size + 2, 31) }.disabled(size >= 31)
                    Button("Diminuir", systemImage: "minus") { size = max(size - 2, 15) }.disabled(size <= 15)
                }
                .menuActionDismissBehavior(.disabled)
            }
            ToolbarItemGroup(placement: .bottomBar) {
                step("Capítulo anterior", "chevron.left", offset: -1)
                Spacer()
                step("Próximo capítulo", "chevron.right", offset: 1)
            }
        }
    }

    private func step(_ title: String, _ symbol: String, offset: Int) -> some View {
        let target = bible.chapter(after: reference, offset: offset)
        return Button(title, systemImage: symbol) {
            if let target { reference = target }
        }
        .disabled(target == nil)
    }

    private func row(_ verse: Verse) -> some View {
        let isHighlighted = reference.verses?.contains(verse.number) == true
        let number = Text(verbatim: "\(verse.number)  ")
            .font(.system(size: size * scale * 0.68, weight: .semibold))
            .foregroundStyle(Color(.inkSoft))
        return Text("\(number)\(verse.text)")
            .font(.system(size: size * scale, design: .serif))
            .lineSpacing(size * 0.32)
            .foregroundStyle(Color(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isHighlighted ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(.clear),
                        in: .rect(cornerRadius: 12, style: .continuous))
            .contentShape(.rect)
            .contextMenu {
                let title = bible.title(BibleReference(
                    bookID: reference.bookID, chapter: reference.chapter, verses: verse.number...verse.number
                ))
                let text = "\(verse.text) (\(title))"
                Button("Copiar", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                ShareLink("Compartilhar", item: text)
            }
            .accessibilityLabel("Versículo \(verse.number). \(verse.text)")
    }
}
