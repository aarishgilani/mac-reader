/// Counts down reading time. Time spent paused does not count.
struct SleepTimer {
    static let choices = [15, 30, 45, 60, 90]

    /// Zero means off.
    var minutes = 0 { didSet { seconds = minutes * 60 } }
    private var seconds = 0

    var isUp: Bool { minutes > 0 && seconds == 0 }
    /// Rounded up, so it never says 0 while time is left.
    var minutesLeft: Int { (seconds + 59) / 60 }

    /// Call once for every second of reading.
    mutating func tick() { if seconds > 0 { seconds -= 1 } }
}
