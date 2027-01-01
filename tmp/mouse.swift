// mouse list            prints Readingale's windows on screen, front to back, among everyone's
// mouse menu            clicks the button at the bottom right of Readingale's menu
import AppKit
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
var menu: CGRect?
for (order, window) in all.enumerated() {
    let owner = window[kCGWindowOwnerName as String] as? String ?? "", layer = window[kCGWindowLayer as String] as? Int ?? 0
    let box = CGRect(dictionaryRepresentation: window[kCGWindowBounds as String] as! CFDictionary)!
    guard owner == "Readingale" || (layer == 0 && box.height > 50) else { continue }
    print("  window \(order): \(owner) layer \(layer) \(Int(box.minX)),\(Int(box.minY)) \(Int(box.width))x\(Int(box.height))")
    if owner == "Readingale" && layer > 0 && box.height > 300 { menu = box }
}
if CommandLine.arguments[1] == "menu" {
    guard let menu else { print("  no menu"); exit(1) }
    let point = CGPoint(x: menu.maxX - 46, y: menu.maxY - 27)
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)!.post(tap: .cghidEventTap)
        usleep(120_000)
    }
    print("  clicked \(Int(point.x)),\(Int(point.y))")
}
