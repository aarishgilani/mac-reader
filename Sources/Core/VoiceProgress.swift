import Foundation

/// Turns a line printed by install_voice.sh into how much of the voice has arrived, 0 to 1.
enum VoiceProgress {
    /// Where each stage starts, and how much of the whole it makes up.
    private static let stages: [(name: String, start: Double, size: Double)] = [
        ("Getting ready", 0, 0.05), ("Setting up the voice engine", 0.05, 0.08),
        ("Downloading voices", 0.13, 0.07), ("Downloading the voice model", 0.2, 0.8),
    ]

    static func part(_ line: String) -> Double? {
        guard let stage = stages.first(where: { line.hasPrefix($0.name) }) else { return nil }
        let percent = line.split(separator: " ").last.flatMap { Double($0.dropLast()) } ?? 0
        return stage.start + stage.size * min(max(percent / 100, 0), 1)
    }
}
