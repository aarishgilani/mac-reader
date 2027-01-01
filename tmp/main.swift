// A stand-in book, and a walk through the bird on the page with the app's real Reader.
import AppKit
import SwiftUI

let pages = [["It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife.",
  "However little known the feelings or views of such a man may be on his first entering a neighbourhood, this truth is so well fixed in the minds of the surrounding families, that he is considered as the rightful property of some one or other of their daughters.",
  "“My dear Mr. Bennet,” said his lady to him one day, “have you heard that Netherfield Park is let at last?”",
  "Mr. Bennet replied that he had not.", "“But it is,” returned she; “for Mrs. Long has just been here, and she told me all about it.”",
  "Mr. Bennet made no answer.", "“Do not you want to know who has taken it?” cried his wife impatiently.", "“You want to tell me, and I have no objection to hearing it.”", "This was invitation enough.", "“Why, my dear, you must know, Mrs. Long says that Netherfield is taken by a young man of large fortune from the north of England; that he came down on Monday in a chaise and four to see the place, and was so much delighted with it that he agreed with Mr. Morris immediately.”", "He is to take possession before Michaelmas, and some of his servants are to be in the house by the end of next week.", "“What is his name?” she was asked, and she answered that it was Bingley."],
 ["Within a short walk of Longbourn lived a family with whom the Bennets were particularly intimate.",
  "Sir William Lucas had been formerly in trade in Meryton, where he had made a tolerable fortune.",
  "The distinction had perhaps been felt too strongly.", "It had given him a disgust to his business, and to his residence in a small market town."]]
let args = CommandLine.arguments, truth = "/tmp/truth.json", app = NSApplication.shared

if args.count > 1 && args[1] == "book" || args.count > 1 && args[1] == "cover" {
    app.setActivationPolicy(.regular)
    let book = args[1] == "book"
    let w = NSWindow(contentRect: book ? NSRect(x: 60, y: 120, width: 640, height: 560) : NSRect(x: 90, y: 400, width: 400, height: 260),
                     styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    w.title = book ? "Pride" : "Cover"
    let v = NSTextView(frame: w.contentView!.bounds); v.autoresizingMask = [.width, .height]; v.isEditable = false; v.isSelectable = false
    v.textContainerInset = NSSize(width: 50, height: 60); w.contentView = v; _ = v.layoutManager
    var page = 0
    func show() {
        let style = NSMutableParagraphStyle(); style.lineSpacing = 7
        v.textStorage!.setAttributedString(NSAttributedString(string: book ? pages[page].joined(separator: " ") : "", attributes: [.font: NSFont(name: "Georgia", size: 14)!, .paragraphStyle: style]))
    }
    func say() {
        let l = v.layoutManager!, c = v.textContainer!; l.ensureLayout(for: c)
        var out: [[Double]] = []
        for s in pages[page] {
            let r = (v.string as NSString).range(of: s), g = l.glyphRange(forCharacterRange: NSRange(location: r.location, length: 1), actualCharacterRange: nil)
            let b = l.boundingRect(forGlyphRange: g, in: c), o = v.textContainerOrigin
            out.append([b.midX + o.x, b.minY + o.y + (w.frame.height - v.frame.height), b.height])
        }
        try? JSONEncoder().encode(out).write(to: URL(fileURLWithPath: truth), options: .atomic)
    }
    show(); w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
    var keep: [DispatchSourceSignal] = []
    func on(_ s: Int32, _ f: @escaping () -> Void) { signal(s, SIG_IGN); let d = DispatchSource.makeSignalSource(signal: s, queue: .main); d.setEventHandler(handler: f); d.resume(); keep.append(d) }
    on(SIGUSR1) { var f = w.frame; f.size.width = f.width > 600 ? 560 : 640; w.setFrame(f, display: true) }
    on(SIGUSR2) { page = 1 - page; show() }
    if book { Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in say() } }
    app.run(); exit(0)
}

app.setActivationPolicy(.accessory)
var bad = false
func ok(_ name: String, _ pass: Bool, _ note: String = "") { print(pass ? "ok   \(name) \(note)" : "FAIL \(name) \(note)"); if !pass { bad = true }; fflush(stdout) }
struct Win { let id: Int, pid: Int32, box: CGRect, layer: Int, owner: String }
func windows() -> [Win] {
    (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]).map {
        Win(id: $0[kCGWindowNumber as String] as! Int, pid: Int32($0[kCGWindowOwnerPID as String] as! Int), box: CGRect(dictionaryRepresentation: $0[kCGWindowBounds as String] as! CFDictionary)!,
            layer: $0[kCGWindowLayer as String] as! Int, owner: $0[kCGWindowOwnerName as String] as? String ?? "") }
}
func run(_ what: String) -> Process { let p = Process(); p.executableURL = URL(fileURLWithPath: args[0]); p.arguments = [what]; try! p.run(); return p }
func shell(_ c: String) { let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = ["-c", c]; try! p.run(); p.waitUntilExit() }
func shot(_ n: String) { shell("screencapture -x /tmp/s.png; sips -s format jpeg -s formatOptions 70 --resampleWidth 1200 /tmp/s.png --out /tmp/\(n).jpg >/dev/null; echo 'JPG \(n)'; base64 -i /tmp/\(n).jpg | fold -w 20000; echo; echo END") }
func post(_ t: CGEventType, _ p: CGPoint) { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap) }
func plain(_ s: String) -> String { s.lowercased().filter(\.isLetter) }
func nap(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }

nonisolated func drag(_ birdID: Int, _ bookID: Int, _ rest: CGPoint, _ grab: CGPoint) -> [Double] {
    var off: [Double] = []
    post(.mouseMoved, grab); usleep(200_000); post(.leftMouseDown, grab); usleep(150_000)
    var at = grab
    for i in 0..<240 {
        let t: Double = Double(i) / 240
        let dx: Double = 260 * sin(t * Double.pi * 1.5), dy: Double = 90 * sin(t * Double.pi)
        at = CGPoint(x: grab.x + dx, y: grab.y + dy)
        post(.leftMouseDragged, at); usleep(8_000)
        let all = windows()
        if let b = all.first(where: { $0.id == birdID }), let w = all.first(where: { $0.id == bookID }) {
            let ex: Double = b.box.minX - w.box.minX - rest.x, ey: Double = b.box.minY - w.box.minY - rest.y
            off.append((ex * ex + ey * ey).squareRoot())
        } else { off.append(-1) }
        if i == 90 { shot("b3drag") }
    }
    post(.leftMouseUp, at)
    return off
}

Task { @MainActor in
    print("can see \(Permissions.canSee)")
    let book = run("book"); await nap(3)
    let me = ProcessInfo.processInfo.processIdentifier
    func bird() -> Win? { windows().first { $0.pid == me && $0.layer == 0 } }
    func page() -> Win? { windows().first { $0.pid == book.processIdentifier && $0.layer == 0 } }
    func offset(_ s: String, _ p: Int = 0) -> (Double, Double, Double)? {   // feet minus the real first letter
        guard let b = bird(), let w = page(), let i = pages[p].firstIndex(where: { plain($0) == plain(s) }), let d = try? Data(contentsOf: URL(fileURLWithPath: truth)),
              let t = try? JSONDecoder().decode([[Double]].self, from: d), i < t.count else { return nil }
        let x: Double = b.box.minX + b.box.width * 0.446 - w.box.minX
        let y: Double = b.box.minY + b.box.width * 0.689 - w.box.minY
        return (x - t[i][0], y - t[i][1], t[i][2])
    }
    let reader = Reader(); reader.birdOnPage = false; reader.speed = 1.6
    print("voice \(reader.voice?.name ?? "none")")
    reader.start(.frontWindow); for _ in 0..<40 where reader.sentence.isEmpty { await nap(0.5) }
    print("  reading: \(reader.sentence) | \(reader.status)")
    ok("off by default: no bird", bird() == nil && !reader.sentence.isEmpty)
    reader.birdOnPage = true; await nap(0.6); shot("b1start")
    var seen = Set<String>()
    for _ in 0..<160 {
        let s = reader.sentence; await nap(0.55)
        if s == reader.sentence, !s.isEmpty, !seen.contains(s) {
            seen.insert(s)
            if let o = offset(s) { ok("on its sentence", abs(o.0) < 14 && abs(o.1) < o.2, String(format: "dx %.1f dy %.1f line %.0f \(s.prefix(24))", o.0, o.1, o.2)) } else { ok("on its sentence", false, "no bird: \(s.prefix(30))") }
            if seen.count == 3 { shot("b2third") }
            if seen.count >= 4 { break }
        }
    }
    reader.speed = 0.7; reader.togglePause(); await nap(1)
    let paused = reader.sentence

    // a real drag with the mouse
    if let b = bird(), let w = page() {
        let rest = CGPoint(x: b.box.minX - w.box.minX, y: b.box.minY - w.box.minY), grab = CGPoint(x: w.box.midX + 120, y: w.box.minY + 12)
        let result = await Task.detached { drag(b.id, w.id, rest, grab) }.value
        let good = result.filter { $0 >= 0 }.sorted()
        await nap(0.5)
        let end = page()!, e = offset(paused)
        print("  window moved \(Int(end.box.minX - w.box.minX)),\(Int(end.box.minY - w.box.minY)); samples \(result.count), bird missing in \(result.count - good.count)")
        print(String(format: "  behind during the drag: middle %.1f pt, 95%% %.1f pt, worst %.1f pt", good[good.count / 2], good[good.count * 95 / 100], good.last!))
        ok("the window really moved", hypot(end.box.minX - w.box.minX, end.box.minY - w.box.minY) > 40)
        ok("stays with the window", good[good.count / 2] < 12 && result.count - good.count < 3)
        ok("exact when it stops", e != nil && abs(e!.0) < 14 && abs(e!.1) < e!.2)
        shot("b4dropped")
    } else { ok("drag", false, "no bird") }

    var u = rusage(); getrusage(RUSAGE_SELF, &u); func cpu() -> Double { getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
    await nap(4); var c = cpu(); await nap(5); print(String(format: "  processor while paused: %.1f%% of a core", (cpu() - c) * 20))
    reader.togglePause(); await nap(1); c = cpu(); await nap(4); print(String(format: "  while reading: %.1f%%", (cpu() - c) * 25)); reader.togglePause(); await nap(0.6)
    reader.birdOnPage = false; reader.togglePause(); await nap(1); c = cpu(); await nap(3); print(String(format: "  reading without the bird: %.1f%%", (cpu() - c) * 33)); reader.togglePause(); reader.birdOnPage = true; await nap(0.6)

    let cover = run("cover"); await nap(3)
    let order = windows().filter { $0.layer == 0 }.map { $0.pid == me ? "bird" : $0.pid == cover.processIdentifier ? "cover" : $0.pid == book.processIdentifier ? "book" : $0.owner }
    print("  front to back: \(order)")
    ok("behind what covers the book", order.firstIndex(of: "cover") ?? 9 < order.firstIndex(of: "bird") ?? 0 && order.firstIndex(of: "bird") ?? 9 < order.firstIndex(of: "book") ?? 0); shot("b5cover")
    cover.terminate(); await nap(1)
    if let w = page() { post(.leftMouseDown, CGPoint(x: w.box.midX + 120, y: w.box.minY + 12)); post(.leftMouseUp, CGPoint(x: w.box.midX + 120, y: w.box.minY + 12)) }
    await nap(0.6); let o2 = windows().filter { $0.layer == 0 }; ok("still out after the book is clicked", (o2.firstIndex { $0.pid == me } ?? 9) < (o2.firstIndex { $0.pid == book.processIdentifier } ?? 0))

    let now = reader.sentence; print("  \(reader.state) | \(now.prefix(40))")
    kill(book.processIdentifier, SIGUSR1); await nap(0.3); ok("hides while the page is laid out again", bird() == nil); await nap(4)
    if let o = offset(now) { ok("finds its sentence after resizing", abs(o.0) < 14 && abs(o.1) < o.2, String(format: "dx %.1f dy %.1f", o.0, o.1)) } else { ok("finds its sentence after resizing", false) }; shot("b6resized")
    func wiggle() { if let w = page() { post(.mouseMoved, CGPoint(x: w.box.midX + .random(in: 0...30), y: w.box.maxY - 30)) } }
    kill(book.processIdentifier, SIGUSR2); for _ in 0..<5 { wiggle(); await nap(0.8) }; ok("hides when you turn the page yourself", bird() == nil); shot("b7turned")
    kill(book.processIdentifier, SIGUSR2); for _ in 0..<5 { wiggle(); await nap(0.8) }; ok("comes back with its page", bird() != nil)
    shell("osascript -e 'tell application \"System Events\" to set visible of (first process whose unix id is \(book.processIdentifier)) to false'"); await nap(1); ok("hides with the book", page() == nil && bird() == nil); 
    shell("osascript -e 'tell application \"System Events\" to set visible of (first process whose unix id is \(book.processIdentifier)) to true'"); await nap(1); ok("returns with the book", bird() != nil)
    reader.stop(); await nap(0.5); ok("leaves when stopped", bird() == nil)

    if let w = page() { post(.leftMouseDown, CGPoint(x: w.box.midX + 120, y: w.box.minY + 12)); post(.leftMouseUp, CGPoint(x: w.box.midX + 120, y: w.box.minY + 12)) }
    await nap(1); reader.speed = 0.7; reader.sentencePause = 1; reader.start(.frontWindow); await nap(2); reader.sleepMinutes = 1
    for _ in 0..<100 where reader.state != .idle { await nap(1) }
    await nap(1); print("  \(reader.status)")
    if reader.fellAsleep { ok("asleep on the last sentence", bird() != nil); shot("b8asleep"); reader.wake(); await nap(0.5); ok("leaves once you have looked", bird() == nil) } else { ok("sleep timer ended the reading", false) }
    book.terminate(); exit(bad ? 1 : 0)
}
app.run()
