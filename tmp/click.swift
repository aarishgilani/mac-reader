// click icon | menu | key <code>
import AppKit
let a = CommandLine.arguments
func wins() -> [(CGRect, Int)] { (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]).filter { ($0[kCGWindowOwnerName as String] as? String) == "Readingale" }.map { (CGRect(dictionaryRepresentation: $0[kCGWindowBounds as String] as! CFDictionary)!, $0[kCGWindowLayer as String] as! Int) } }
func click(_ p: CGPoint) { for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap); usleep(150_000) } }
if a[1] == "key" { for d in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: UInt16(a[2])!, keyDown: d)!.post(tap: .cghidEventTap); usleep(80_000) }; exit(0) }
for w in wins() { print("  window \(w)") }
if a[1] == "icon" { if let w = wins().first(where: { $0.0.height < 50 }) { click(CGPoint(x: w.0.midX, y: w.0.midY)) } else { print("  no icon") } }
if a[1] == "at", let w = wins().first(where: { $0.0.width == 330 || $0.0.height > 300 }) { click(CGPoint(x: w.0.minX + Double(a[2])!, y: w.0.minY + Double(a[3])!)) }
