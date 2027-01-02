import AppKit
let app = NSApplication.shared; app.setActivationPolicy(.accessory)
func nap(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
func note(_ s: String) { try? (((try? String(contentsOfFile: "/tmp/server.log", encoding: .utf8)) ?? "")).count.description.write(toFile: "/tmp/x", atomically: true, encoding: .utf8); print("  step: \(s)"); fflush(stdout); let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = ["-c", "echo 'STEP \(s)' >> /tmp/server.log"]; try! p.run(); p.waitUntilExit() }
Task { @MainActor in
    let usage = Usage(), reader = Reader(); reader.onStart = usage.startedReading
    print("  available \(usage.isAvailable) shared \(usage.isShared) can see \(Permissions.canSee)")
    note("opened"); usage.appOpened(); await nap(3)
    for n in 1...2 { note("read \(n)"); reader.start(.frontWindow); await nap(8); print("  \(reader.status) | \(reader.sentence.prefix(50))"); reader.stop() }
    note("try the voice"); reader.readAloud("Hello there."); await nap(4); reader.stop()
    note("off"); usage.isShared = false; await nap(1); reader.start(.frontWindow); usage.appOpened(); await nap(8); reader.stop()
    func sh(_ c: String) { let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = ["-c", c]; try! p.run(); p.waitUntilExit() }
    usage.isShared = true; await nap(3); note("offline"); sh("pkill -f tmp/server.py"); await nap(1); usage.appOpened(); usage.appOpened(); await nap(3)
    usage.isShared = false; await nap(1); sh("nohup python3 tmp/server.py >> /tmp/server.log 2>&1 &"); await nap(2); note("online, off"); await nap(7)
    note("on again"); usage.isShared = true; await nap(1); reader.start(.frontWindow); await nap(8); reader.stop()
    exit(0)
}
app.run()
