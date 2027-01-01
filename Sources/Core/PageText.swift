import Foundation

/// One line of recognised text. Coordinates are 0...1 with the origin at the TOP left.
struct TextLine: Equatable {
    var text: String
    var x, y, w, h: Double
    var maxX: Double { x + w }
    var maxY: Double { y + h }
}

/// A page turned into speakable text.
struct PageText: Equatable {
    /// Paragraphs and headings in reading order.
    var blocks: [String] = []
    /// True when the last sentence appears to continue on the next page.
    var endsMidSentence = false
    /// Text in the top/bottom margins, used to spot running headers on the next page.
    var margins: Set<String> = []
    /// The recognised lines behind the blocks, in reading order.
    var lines: [TextLine] = []
}

/// Rebuilds reading order and paragraphs from loose OCR lines.
enum PageParser {
    static let marginSize = 0.09

    static func parse(_ lines: [TextLine],
                      windowTitle: String? = nil,
                      previousMargins: Set<String> = [],
                      isWord: (String) -> Bool = { _ in true }) -> PageText {
        var page = PageText()
        var body: [TextLine] = []
        for var line in lines {
            line.text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.text.isEmpty { continue }
            if line.maxY < marginSize || line.y > 1 - marginSize {
                let key = line.text.lowercased()
                page.margins.insert(key)
                if isPageFurniture(key) || previousMargins.contains(key) || key == windowTitle?.lowercased() {
                    continue
                }
            }
            body.append(line)
        }

        var continues = false
        for column in columns(body) {
            page.lines += rows(column).flatMap { $0 }
            let (blocks, open) = paragraphs(column, isWord: isWord)
            guard let first = blocks.first else { continue }
            if continues, let last = page.blocks.popLast() {
                page.blocks.append(join(last, first, isWord: isWord))
                page.blocks += blocks.dropFirst()
            } else {
                page.blocks += blocks
            }
            continues = open
        }
        page.endsMidSentence = continues
        return page
    }

    /// Page numbers and the "3 pages left in this chapter" style footers.
    static func isPageFurniture(_ text: String) -> Bool {
        let pattern = #"^((page )?\d+( of \d+)?|[ivxlc]+|(page )?\d+( of \d+)?\s*\d+ pages? left.*|\d+ pages? left.*|last page.*|back to .*)$"#
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Splits a two-page spread into left and right pages.
    static func columns(_ lines: [TextLine]) -> [[TextLine]] {
        let left = lines.filter { $0.maxX <= 0.52 }
        let right = lines.filter { $0.x >= 0.48 }
        let crossing = lines.count - left.count - right.count
        guard !left.isEmpty, !right.isEmpty, Double(crossing) <= 0.15 * Double(lines.count) else {
            return [lines]
        }
        return [lines.filter { $0.x < 0.48 }, right]
    }

    /// Groups fragments that sit on the same printed line, each group from left to right.
    private static func rows(_ lines: [TextLine]) -> [[TextLine]] {
        var result: [[TextLine]] = []
        for line in lines.sorted(by: { $0.y + $0.h / 2 < $1.y + $1.h / 2 }) {
            if let previous = result.last?.last {
                let overlap = min(previous.maxY, line.maxY) - max(previous.y, line.y)
                if overlap > 0.5 * min(previous.h, line.h) {
                    result[result.count - 1].append(line)
                    continue
                }
            }
            result.append([line])
        }
        return result.map { $0.sorted { $0.x < $1.x } }
    }

    private static func paragraphs(_ lines: [TextLine],
                                   isWord: (String) -> Bool) -> (blocks: [String], open: Bool) {
        let rows = rows(lines).map { parts in
            let x = parts[0].x, y = parts.map(\.y).min()!
            return TextLine(text: parts.map(\.text).joined(separator: " "), x: x, y: y,
                            w: parts.map(\.maxX).max()! - x, h: parts.map(\.maxY).max()! - y)
        }
        guard let firstRow = rows.first else { return ([], false) }
        let left = rows.map(\.x).min()!, right = rows.map(\.maxX).max()!
        let width = max(right - left, 0.001)
        let pitches = zip(rows, rows.dropFirst()).map { $1.y - $0.y }.sorted()
        let pitch = pitches.isEmpty ? 0 : pitches[(pitches.count - 1) / 2]

        var blocks = [firstRow.text]
        for (previous, row) in zip(rows, rows.dropFirst()) {
            let gap = row.y - previous.y > 1.45 * pitch
            let sizeChange = max(row.h, previous.h) > 1.6 * min(row.h, previous.h)
            let ended = endsSentence(previous.text)
            let indented = row.x - left > 0.02 * width && row.x > previous.x + 0.01 * width
            let shortLine = previous.maxX < right - 0.15 * width
            if gap || sizeChange || (ended && (indented || shortLine)) {
                blocks.append(row.text)
            } else {
                blocks[blocks.count - 1] = join(blocks[blocks.count - 1], row.text, isWord: isWord)
            }
        }
        // Short pages are usually titles or captions, which have no full stop
        // but do not run on to the next page either.
        let lastRow = rows[rows.count - 1]
        let open = rows.count >= 4 && !endsSentence(lastRow.text) && lastRow.maxX > right - 0.25 * width
        return (blocks, open)
    }

    static func endsSentence(_ text: String) -> Bool {
        if Sentences.endsWithTitle(text) { return false }   // "said Mr." / "Malfoy"
        let closers = CharacterSet(charactersIn: "\"'”’)]» ")
        guard let last = text.trimmingCharacters(in: closers).last else { return true }
        return ".!?…:".contains(last)
    }

    /// Joins two pieces of running text, undoing end-of-line hyphenation.
    static func join(_ a: String, _ b: String, isWord: (String) -> Bool = { _ in true }) -> String {
        guard let last = a.last, "-\u{2010}\u{AD}".contains(last) else { return a + " " + b }
        let stem = a.dropLast()
        let head = stem.reversed().prefix { $0.isLetter }.reversed()
        let tail = b.prefix { $0.isLetter }
        guard !head.isEmpty, tail.first?.isLowercase == true else { return a + b }
        return isWord(String(head) + tail) ? stem + b : a + b
    }
}

/// Cuts a paragraph into sentences, the unit that is spoken.
enum Sentences {
    private static let abbreviations: Set<String> = [
        "mr.", "mrs.", "ms.", "dr.", "prof.", "st.", "sr.", "jr.", "vs.", "vol.", "fig.",
        "e.g.", "i.e.", "cf.", "gen.", "col.", "capt.", "lt.", "sgt.", "rev.", "hon.", "mt.",
    ]

    static func split(_ text: String) -> [String] {
        var result: [String] = []
        var start = text.startIndex
        func add(upTo end: String.Index) {
            let piece = text[start..<end].trimmingCharacters(in: .whitespacesAndNewlines)
            start = end
            if piece.isEmpty { return }
            if let last = result.last, continues(last, piece) {
                result[result.count - 1] = last + " " + piece
            } else {
                result.append(piece)
            }
        }
        // A full stop, any closing quotes, a space, and then no lower-case letter
        // (so “Hello!” he said stays whole). Chinese and Japanese use no space.
        let boundary = #"[.!?…]+["'”’)\]»]*\s+(?=["'“‘(\[«]*[^\s\p{Ll}])|[。！？]+[」』”]*"#
        var search = text.startIndex
        while let match = text.range(of: boundary, options: .regularExpression, range: search..<text.endIndex) {
            add(upTo: match.upperBound)
            search = match.upperBound
        }
        add(upTo: text.endIndex)
        // Drop ornaments such as "* * *", which have nothing to pronounce.
        return result.filter { $0.contains { $0.isLetter || $0.isNumber } }
    }

    private static func lastWord(_ text: String) -> String {
        (text.split(separator: " ").last ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "\"'“‘("))
    }

    /// Titles are always followed by a name, so they never end a sentence.
    static func endsWithTitle(_ text: String) -> Bool {
        ["mr.", "mrs.", "ms.", "dr.", "prof.", "capt.", "lt.", "sgt."].contains(lastWord(text).lowercased())
    }

    private static let openers: Set<String> = [
        "the", "a", "an", "he", "she", "it", "they", "we", "you", "i", "his", "her", "this", "that", "these",
        "there", "then", "but", "and", "so", "in", "on", "at", "as", "if", "when", "what", "no", "yes", "after",
    ]

    /// Whether a full stop belongs to an abbreviation, so `next` is the same sentence.
    private static func continues(_ text: String, _ next: String) -> Bool {
        let bare = lastWord(text)
        if bare == "No." || bare == "no." { return next.first!.isNumber }   // "No. 5", but "No. He left."
        // "U.S. Army", but "in the U.S. They left."
        if bare.range(of: #"^([A-Z]\.){2,}$"#, options: .regularExpression) != nil {
            return !openers.contains(next.prefix { $0.isLetter }.lowercased())
        }
        if abbreviations.contains(bare.lowercased()) { return true }
        // An initial, as in "J. K. Rowling". "I." is more often the pronoun.
        return bare.count == 2 && bare.last == "." && bare.first!.isUppercase && bare != "I."
    }
}

/// Turns pages into sentences, holding back one cut in half by a page break.
struct Narration {
    private(set) var carry = ""

    mutating func sentences(for page: PageText, isWord: (String) -> Bool = { _ in true }) -> [String] {
        var blocks = page.blocks
        guard !blocks.isEmpty else { return [] }   // picture page: keep carrying
        if !carry.isEmpty {
            blocks[0] = PageParser.join(carry, blocks[0], isWord: isWord)
            carry = ""
        }
        var result = blocks.flatMap(Sentences.split)
        if page.endsMidSentence, let last = result.popLast() { carry = last }
        return result
    }

    mutating func finish() -> [String] {
        defer { carry = "" }
        return carry.isEmpty ? [] : [carry]
    }
}

/// Where a sentence starts on the page: the middle of its first letter, and the top and height of its line, 0...1.
struct Spot: Equatable {
    var x, y, h: Double
}

/// Finds sentences on a page, one after the other. Only letters and digits are compared, so joined lines,
/// mended hyphens and punctuation make no difference.
struct SentenceFinder {
    private var letters: [Character] = []
    private var spots: [Spot] = []
    /// Places where a word starts.
    private var starts: [Bool] = []
    private var next = 0

    init(_ lines: [TextLine]) {
        for line in lines {
            var inWord = false
            let width = line.w / Double(max(line.text.count, 1))
            for (index, character) in line.text.enumerated() {
                let plain = Self.letters(String(character))
                for letter in plain {
                    letters.append(letter)
                    spots.append(Spot(x: line.x + (Double(index) + 0.5) * width, y: line.y, h: line.h))
                    starts.append(!inWord)
                    inWord = true
                }
                if plain.isEmpty { inWord = false }
            }
        }
    }

    private static func letters(_ text: String) -> [Character] {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    /// Looks from the end of the last sentence it found.
    mutating func find(_ sentence: String) -> Spot? {
        let wanted = Self.letters(sentence)
        guard let first = wanted.first, !letters.isEmpty else { return nil }
        if wanted.count <= letters.count - next {
            for start in next...(letters.count - wanted.count)
            where starts[start] && letters[start] == first && letters[start..<start + wanted.count].elementsEqual(wanted) {
                next = start + wanted.count
                return spots[start]
            }
        }
        // It may have started on the page before. Short matches are left out, as they could be chance.
        if next == 0 {
            for length in stride(from: min(wanted.count, letters.count), through: 4, by: -1)
            where letters.prefix(length).elementsEqual(wanted.suffix(length)) {
                next = length
                return spots[0]
            }
        }
        return nil
    }
}

/// Small greyscale copy of a page, compared to tell when a page turn is done.
struct Thumbnail {
    static let side = 96
    var pixels: [UInt8]

    func differs(from other: Thumbnail) -> Bool {
        // Skip the top strip: the toolbar fades in and out there.
        let start = Thumbnail.side * Thumbnail.side / 10
        var changed = 0
        for i in start..<pixels.count where abs(Int(pixels[i]) - Int(other.pixels[i])) > 8 { changed += 1 }
        return changed > (pixels.count - start) / 100
    }
}

/// One look at the book window.
struct PageShot {
    var thumbnail: Thumbnail
    var lines: [TextLine]

    /// Text without the margins, where toolbars and page numbers come and go.
    private var body: [String] {
        lines.filter { $0.maxY >= PageParser.marginSize && $0.y <= 1 - PageParser.marginSize }.map(\.text)
    }

    func isNewPage(after old: PageShot) -> Bool {
        let new = body, previous = old.body
        if new.isEmpty && previous.isEmpty { return thumbnail.differs(from: old.thumbnail) }
        return new != previous
    }
}
