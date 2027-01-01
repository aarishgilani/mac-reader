import Foundation

var failures = 0
func check<T: Equatable>(_ got: T, _ want: T, _ name: String) {
    if got == want { print("ok   \(name)") } else { failures += 1; print("FAIL \(name)\n  got  \(got)\n  want \(want)") }
}
/// Lays out text lines in a column. A leading ">" indents, a trailing "<" makes a short line.
func column(_ texts: [String], x: Double = 0.1, w: Double = 0.8, y: Double = 0.15) -> [TextLine] {
    texts.enumerated().compactMap { i, raw in
        if raw.isEmpty { return nil }
        let indent = raw.hasPrefix(">"), short = raw.hasSuffix("<")
        let text = raw.trimmingCharacters(in: CharacterSet(charactersIn: "><"))
        let dx = indent ? 0.05 * w : 0
        return TextLine(text: text, x: x + dx, y: y + Double(i) * 0.04, w: (short ? 0.4 * w : w) - dx, h: 0.025)
    }
}

let one = column([">It was a bright cold day in April, and the", "clocks were strik-", "ing thirteen.<",
                  ">Mr. Smith slipped quickly through the", "glass doors.<"])
check(PageParser.parse(one).blocks, ["It was a bright cold day in April, and the clocks were striking thirteen.",
      "Mr. Smith slipped quickly through the glass doors."], "paragraphs, hyphenation")
check(PageParser.parse(one.reversed()).blocks, PageParser.parse(one).blocks, "input order does not matter")

let spread = column(["Left one runs on and", "left two runs on and", "left three runs on and", "left four goes to the"], x: 0.05, w: 0.4)
    + column(["right page here.<", ">Second paragraph starts and", "goes on until the", "very end of this"], x: 0.55, w: 0.4)
let sp = PageParser.parse(spread.shuffled())
check(sp.blocks, ["Left one runs on and left two runs on and left three runs on and left four goes to the right page here.",
      "Second paragraph starts and goes on until the very end of this"], "two-page spread")
check(sp.endsMidSentence, true, "sentence runs over the page")
check(PageParser.parse(column(["Left text is here", "and it ends."], x: 0.05, w: 0.4) + column(["Tail."], x: 0.55, w: 0.1)).blocks,
      ["Left text is here and it ends.", "Tail."], "nearly empty right page")

let furniture = [TextLine(text: "Nineteen Eighty-Four", x: 0.4, y: 0.02, w: 0.2, h: 0.02),
                 TextLine(text: "Part One", x: 0.4, y: 0.05, w: 0.2, h: 0.02),
                 TextLine(text: "12 of 340", x: 0.45, y: 0.95, w: 0.1, h: 0.02),
                 TextLine(text: "3 pages left in this chapter", x: 0.7, y: 0.95, w: 0.2, h: 0.02)]
check(PageParser.parse(furniture + one, windowTitle: "Nineteen Eighty-Four", previousMargins: ["part one"]).blocks,
      PageParser.parse(one).blocks, "headers and footers dropped")
check(PageParser.parse(column(["CHAPTER ONE<", "", "The start of the text", "is here."])).blocks,
      ["CHAPTER ONE", "The start of the text is here."], "heading on its own")
check(PageParser.parse(column(["The Great Gatsby"])).endsMidSentence, false, "title page is not carried over")

check(PageParser.join("a well-", "known man", isWord: { $0 != "wellknown" }), "a well-known man", "real hyphen kept")
check(PageParser.join("the Anglo-", "Saxon", isWord: { _ in true }), "the Anglo-Saxon", "capital after hyphen")

check(Sentences.split("Mr. Smith met Dr. J. K. Jones. “Hello!” he said. * * *"),
      ["Mr. Smith met Dr. J. K. Jones.", "“Hello!” he said."], "abbreviations")

check(Sentences.split("“No. He lied.” See No. 5 there. The U.S. Army left the U.S. They won."),
      ["“No.", "He lied.”", "See No. 5 there.", "The U.S. Army left the U.S.", "They won."], "No. and U.S.")
check(PageParser.endsSentence("said Mr."), false, "Mr. at the end of a line")

var n = Narration()
check(n.sentences(for: PageText(blocks: ["Done. The sentence is bro-"], endsMidSentence: true)), ["Done."], "carry held back")
check(n.sentences(for: PageText()), [], "picture page keeps carry")
check(n.sentences(for: PageText(blocks: ["ken here. Next."])), ["The sentence is broken here.", "Next."], "carry joined")
check(n.finish(), [], "carry used up")

let a = Thumbnail(pixels: .init(repeating: 200, count: 96 * 96))
var toolbar = a, page = a
for i in 0..<(96 * 8) { toolbar.pixels[i] = 0 }
for i in 3000..<3400 { page.pixels[i] = 150 }
check(a.differs(from: toolbar), false, "toolbar is not a page turn")
check(a.differs(from: page), true, "page turn seen")

check(Sentences.split("It cost 3.5 dollars... or so. “Really?” Yes! I am I. Then go."),
      ["It cost 3.5 dollars... or so.", "“Really?”", "Yes!", "I am I.", "Then go."], "sentence ends")
check(PageShot(thumbnail: a, lines: furniture + one).isNewPage(after: PageShot(thumbnail: a, lines: one)), false, "toolbar text is not a new page")
check(PageShot(thumbnail: a, lines: column(["For my mother."])).isNewPage(after: PageShot(thumbnail: a, lines: [])), true, "sparse page is new")
check(PageShot(thumbnail: page, lines: []).isNewPage(after: PageShot(thumbnail: a, lines: [])), true, "picture page is new")

var timer = SleepTimer()
timer.tick()
check(timer.isUp, false, "sleep timer off never ends")
timer.minutes = 15
timer.tick()
check([timer.minutesLeft, timer.isUp ? 1 : 0], [15, 0], "sleep timer rounds up")
for _ in 0..<898 { timer.tick() }
check([timer.minutesLeft, timer.isUp ? 1 : 0], [1, 0], "sleep timer last second")
timer.tick()
check([timer.minutesLeft, timer.isUp ? 1 : 0], [0, 1], "sleep timer ends")
timer.minutes = 30
check([timer.minutesLeft, timer.isUp ? 1 : 0], [30, 0], "sleep timer can be extended")

check(["Getting ready: 50%", "Setting up the voice engine...", "Downloading voices: 100%", "Downloading the voice model: 50%", "curl: error"]
        .map { VoiceProgress.part($0).map { Int(($0 * 1000).rounded()) } }, [25, 50, 200, 600, nil], "how much of the voice has arrived")

// Where the sentences are
func starts(_ page: PageText, _ sentences: [String]) -> [String] {
    var finder = SentenceFinder(page.lines)
    return sentences.map { sentence in
        finder.find(sentence).map { String(format: "%.2f %.2f", $0.x, $0.y) } ?? "-"
    }
}
let onePage = PageParser.parse(one.shuffled())
check(starts(onePage, ["It was a bright cold day in April, and the clocks were striking thirteen.",
                       "Mr. Smith slipped quickly through the glass doors."]), ["0.15 0.15", "0.15 0.27"], "sentences found on the page")
check(starts(PageParser.parse(column(["One. Two. He said no and", "no. No. Then he left."])), ["One.", "Two.", "He said no and no.", "No.", "Then he left."]),
      ["0.12 0.15", "0.28 0.15", "0.45 0.15", "0.27 0.19", "0.42 0.19"], "a short sentence is found at its own place")
check(starts(sp, ["Second paragraph starts and goes on until the very end of this"]), ["0.58 0.19"], "found on the right-hand page")
check(starts(onePage, ["He had been out since before it was a bright cold day in April, and the clocks were striking thirteen.",
                       "Mr. Smith slipped quickly through the glass doors."]), ["0.15 0.15", "0.15 0.27"], "started on the page before")
check(starts(onePage, ["Call me Ishmael."]), ["-"], "a sentence from another page")
check(starts(PageText(), ["Hello."]), ["-"], "a page without text")

print(failures == 0 ? "All passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
