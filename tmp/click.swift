// click list | click <x> <y>   points are from the top left of Readingale's welcome window
import AppKit
if CommandLine.arguments[1] == "notify" {   // what flipping the real switch sends
    DistributedNotificationCenter.default().postNotificationName(.init("com.apple.accessibility.api"), object: nil, userInfo: nil, deliverImmediately: true)
    RunLoop.main.run(until: Date() + 0.5); exit(0)
}
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
var box: CGRect?
for (order, w) in all.enumerated() where (w[kCGWindowLayer as String] as? Int) == 0 {
    let owner = w[kCGWindowOwnerName as String] as? String ?? "", b = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
    print("  window \(order): \(owner) \(Int(b.minX)),\(Int(b.minY)) \(Int(b.width))x\(Int(b.height))")
    if owner == (CommandLine.arguments.count == 4 ? CommandLine.arguments[3] : "Readingale") && box == nil { box = b }
}
let a = CommandLine.arguments
if a.count >= 3 {
    guard let box else { print("  no welcome window"); exit(1) }
    let point = CGPoint(x: box.minX + Double(a[1])!, y: box.minY + Double(a[2])!)
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)!.post(tap: .cghidEventTap); usleep(120_000)
    }
}
