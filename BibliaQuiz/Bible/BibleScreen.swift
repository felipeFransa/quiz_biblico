import QuizCore
import SwiftUI

private enum Route: Hashable {
    case book(BibleBook)
    case chapter(BibleReference)
}

private enum Testament: String, CaseIterable, Identifiable {
    case old, new
    var id: Self { self }
    var title: String { self == .old ? "Antigo (39)" : "Novo (27)" }
}

struct BibleScreen: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Preference.lastBibleBook) private var lastBookID = ""
    @AppStorage(Preference.lastBibleChapter) private var lastChapter = 1
    @State private var query = ""
    @State private var testament = Testament.old

    var body: some View {
        NavigationStack {
            Group {
                if let bible = model.engine?.bible {
                    content(bible)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.page), ignoresSafeAreaEdges: .all)
                }
            }
            .navigationTitle("Bíblia")
            .navigationDestination(for: Route.self) { route in
                if let bible = model.engine?.bible {
                    switch route {
                    case .book(let book): ChapterGrid(bible: bible, book: book)
                    case .chapter(let reference): Reader(bible: bible, start: reference)
                    }
                }
            }
        }
    }

    private func content(_ bible: Bible) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if query.isEmpty {
                    if let lastBook = bible.book(lastBookID), (1...lastBook.chapters.count).contains(lastChapter) {
                        continueReadingCard(bible: bible, book: lastBook, chapter: lastChapter)
                    } else {
                        quickStartStrip(bible: bible)
                    }

                    Picker("Testamento", selection: $testament) {
                        ForEach(Testament.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    bookList(testament == .old ? Array(bible.oldTestament) : Array(bible.newTestament))
                } else {
                    searchResults(bible)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(Color(.page), ignoresSafeAreaEdges: .all)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Livro ou referência, como João 3:16")
        .autocorrectionDisabled()
    }

    private func continueReadingCard(bible: Bible, book: BibleBook, chapter: Int) -> some View {
        let reference = BibleReference(bookID: book.id, chapter: chapter)
        return NavigationLink(value: Route.chapter(reference)) {
            SurfaceCard(radius: 20, padding: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "bookmark.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 40, height: 40)
                        .background(.tint.opacity(0.14), in: .circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Continuar leitura")
                            .font(.caption.weight(.semibold))
                            .textCase(.uppercase)
                            .tracking(0.4)
                            .foregroundStyle(.tint)
                        Text(bible.title(reference))
                            .font(.headline)
                            .foregroundStyle(Color(.ink))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(.inkSoft))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Continuar leitura em \(bible.title(reference))")
    }

    private func quickStartStrip(bible: Bible) -> some View {
        let picks = ["Salmos 23", "João 3", "Romanos 8"].compactMap { text -> (String, BibleReference)? in
            guard let ref = bible.reference(text) else { return nil }
            return (text, ref)
        }
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Leituras clássicas")
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(picks, id: \.0) { title, ref in
                        NavigationLink(value: Route.chapter(ref)) {
                            Label(title, systemImage: "book.pages")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color(.ink))
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(Color(.panel), in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    @ViewBuilder
    private func searchResults(_ bible: Bible) -> some View {
        let directReference = bible.reference(query)
        let matchingBooks = bible.books.filter { $0.name.localizedStandardContains(query) }

        if let reference = directReference {
            let title = bible.title(reference)
            let preview = bible.passage(reference, limit: 2)
            NavigationLink(value: Route.chapter(reference)) {
                SurfaceCard(radius: 20, padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "text.book.closed.fill")
                                .foregroundStyle(.tint)
                            Text(title)
                                .font(.headline)
                                .foregroundStyle(Color(.ink))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color(.inkSoft))
                        }
                        if let preview {
                            Text(preview.verses.map(\.text).joined(separator: " ") + (preview.isExcerpt ? "…" : ""))
                                .font(.system(.subheadline, design: .serif))
                                .lineSpacing(4)
                                .foregroundStyle(Color(.inkSoft))
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                                .padding(.leading, 10)
                                .overlay(alignment: .leading) {
                                    Capsule().fill(.tint).frame(width: 2.5)
                                }
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
        }

        if !matchingBooks.isEmpty {
            SectionHeading(title: "Livros")
            bookList(matchingBooks)
        }

        if directReference == nil, matchingBooks.isEmpty {
            ContentUnavailableView(
                "Nenhum livro encontrado", systemImage: "magnifyingglass",
                description: Text("Procure pelo nome do livro ou por uma referência, como “Salmos 23”.")
            )
            .padding(.top, 48)
        }
    }

    private func bookList(_ books: [BibleBook]) -> some View {
        SurfaceCard(radius: 20, padding: 0) {
            LazyVStack(spacing: 0) {
                ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                    NavigationLink(value: Route.book(book)) {
                        HStack(spacing: 12) {
                            Text(book.id.uppercased())
                                .font(.caption2.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.tint)
                                .frame(width: 38, height: 30)
                                .background(.tint.opacity(0.11), in: .rect(cornerRadius: 9, style: .continuous))
                            Text(book.name)
                                .font(.body.weight(.medium))
                                .foregroundStyle(Color(.ink))
                            Spacer()
                            Text("\(book.chapters.count) cap.")
                                .font(.footnote)
                                .monospacedDigit()
                                .foregroundStyle(Color(.inkSoft))
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Color(.inkSoft).opacity(0.7))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(book.name), \(book.chapters.count) capítulos")

                    if index < books.count - 1 {
                        Divider().padding(.leading, 64)
                    }
                }
            }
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
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(Preference.lastBibleBook) private var lastBookID = ""
    @AppStorage(Preference.lastBibleChapter) private var lastChapter = 1
    let bible: Bible
    let book: BibleBook

    private var isOldTestament: Bool {
        bible.oldTestament.contains { $0.id == book.id }
    }

    private var resumeChapter: Int? {
        guard lastBookID == book.id, (1...book.chapters.count).contains(lastChapter) else { return nil }
        return lastChapter
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SurfaceCard(radius: 20, padding: 16) {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isOldTestament ? "Antigo Testamento" : "Novo Testamento")
                                .font(.caption.weight(.semibold))
                                .textCase(.uppercase)
                                .tracking(0.5)
                                .foregroundStyle(.tint)
                            Text("\(book.chapters.count) \(book.chapters.count == 1 ? "capítulo" : "capítulos")")
                                .font(.subheadline)
                                .foregroundStyle(Color(.inkSoft))
                        }
                        Spacer()
                        let startChapter = resumeChapter ?? 1
                        NavigationLink(value: Route.chapter(BibleReference(bookID: book.id, chapter: startChapter))) {
                            Label(resumeChapter == nil ? "Começar" : "Cap. \(startChapter)", systemImage: "book.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(colorScheme == .dark ? Color(.page) : .white)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 38)
                                .background(.tint, in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 10)], spacing: 10) {
                    ForEach(1...book.chapters.count, id: \.self) { chapter in
                        let isLastRead = resumeChapter == chapter
                        NavigationLink(value: Route.chapter(BibleReference(bookID: book.id, chapter: chapter))) {
                            Text(chapter, format: .number)
                                .font(.body.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(
                                    isLastRead
                                        ? (colorScheme == .dark ? Color(.page) : .white)
                                        : Color(.ink)
                                )
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(
                                    isLastRead ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.panel)),
                                    in: .rect(cornerRadius: 14, style: .continuous)
                                )
                                .overlay {
                                    if !isLastRead {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(
                                                colorScheme == .dark ? Color.white.opacity(0.08) : Color(.ink).opacity(0.06),
                                                lineWidth: 1
                                            )
                                    }
                                }
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Capítulo \(chapter)")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(Color(.page), ignoresSafeAreaEdges: .all)
        .foregroundStyle(Color(.ink))
        .navigationTitle(book.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct Reader: View {
    let bible: Bible
    @State private var reference: BibleReference
    @AppStorage(Preference.readerSize) private var size = 19.0
    @AppStorage(Preference.lastBibleBook) private var lastBookID = ""
    @AppStorage(Preference.lastBibleChapter) private var lastChapter = 1
    @ScaledMetric(relativeTo: .body) private var scale = 1.0

    init(bible: Bible, start: BibleReference) {
        self.bible = bible
        _reference = State(initialValue: start)
    }

    private var bookName: String {
        bible.book(reference.bookID)?.name ?? reference.bookID
    }

    private var chapterCount: Int {
        bible.book(reference.bookID)?.chapters.count ?? 1
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    chapterHeader
                    ForEach(bible.verses(bookID: reference.bookID, chapter: reference.chapter)) { verse in
                        row(verse).id(verse.number)
                    }
                    chapterFooter
                }
                .padding(.horizontal, 14)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
            .id(BibleReference(bookID: reference.bookID, chapter: reference.chapter))
            .task(id: reference) {
                lastBookID = reference.bookID
                lastChapter = reference.chapter
                if let first = reference.verses?.lowerBound, first > 1 {
                    try? await Task.sleep(for: .milliseconds(80))
                    if !Task.isCancelled {
                        proxy.scrollTo(first, anchor: .center)
                    }
                }
            }
        }
        .background(Color(.page), ignoresSafeAreaEdges: .all)
        .safeAreaInset(edge: .bottom, spacing: 0) { readerBottomBar }
        .navigationTitle(bible.title(BibleReference(bookID: reference.bookID, chapter: reference.chapter)))
        .navigationBarTitleDisplayMode(.inline)
        // A barra de capítulos substitui a barra de abas durante a leitura.
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Tamanho do texto", systemImage: "textformat.size") {
                    Text("Tamanho: \(Int(size)) pt")
                    Button("Aumentar", systemImage: "plus") { size = min(size + 2, 31) }.disabled(size >= 31)
                    Button("Diminuir", systemImage: "minus") { size = max(size - 2, 15) }.disabled(size <= 15)
                    if size != 19 {
                        Divider()
                        Button("Tamanho padrão", systemImage: "arrow.counterclockwise") { size = 19 }
                    }
                }
                .menuActionDismissBehavior(.disabled)
            }
        }
    }

    private var readerBottomBar: some View {
        HStack(spacing: 12) {
            step("Capítulo anterior", "chevron.left", offset: -1)
            Text("\(reference.chapter) de \(chapterCount)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color(.ink))
                .frame(minWidth: 74)
            step("Próximo capítulo", "chevron.right", offset: 1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .glassEffect(.regular.interactive(), in: .capsule)
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background {
            LinearGradient(
                colors: [Color(.page).opacity(0), Color(.page).opacity(0.94), Color(.page)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var chapterHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(bookName)
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.1)
                .foregroundStyle(.tint)
            Text("Capítulo \(reference.chapter)")
                .font(.system(size: 30, weight: .bold, design: .serif))
                .foregroundStyle(Color(.ink))
            Capsule()
                .fill(.tint.opacity(0.28))
                .frame(width: 44, height: 3)
                .padding(.top, 4)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 16)
    }

    private var chapterFooter: some View {
        let prev = bible.chapter(after: reference, offset: -1)
        let next = bible.chapter(after: reference, offset: 1)
        return HStack(spacing: 10) {
            if let prev {
                Button { reference = prev } label: {
                    SurfaceCard(radius: 16, padding: 12) {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left").font(.caption.weight(.bold))
                            Text(bible.title(prev)).lineLimit(1)
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(.ink))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .buttonStyle(.plain)
            }
            if let next {
                Button { reference = next } label: {
                    SurfaceCard(radius: 16, padding: 12) {
                        HStack(spacing: 6) {
                            Text(bible.title(next)).lineLimit(1)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.tint)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 24)
    }

    private func step(_ title: String, _ symbol: String, offset: Int) -> some View {
        let target = bible.chapter(after: reference, offset: offset)
        return Button {
            if let target { reference = target }
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(target == nil ? AnyShapeStyle(Color(.inkSoft).opacity(0.4)) : AnyShapeStyle(.tint))
                .frame(width: 40, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(target == nil)
        .accessibilityLabel(title)
    }

    private func row(_ verse: Verse) -> some View {
        let isHighlighted = reference.verses?.contains(verse.number) == true
        let number = Text(verbatim: "\(verse.number)  ")
            .font(.system(size: size * scale * 0.68, weight: .bold))
            .foregroundStyle(isHighlighted ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.inkSoft)))
        return Text("\(number)\(verse.text)")
            .font(.system(size: size * scale, design: .serif))
            .lineSpacing(size * 0.34)
            .foregroundStyle(Color(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, isHighlighted ? 14 : 10)
            .padding(.trailing, 10)
            .padding(.vertical, 7)
            .background(
                isHighlighted ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear),
                in: .rect(cornerRadius: 14, style: .continuous)
            )
            .overlay(alignment: .leading) {
                if isHighlighted {
                    Capsule()
                        .fill(.tint)
                        .frame(width: 3)
                        .padding(.vertical, 8)
                        .padding(.leading, 4)
                }
            }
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
