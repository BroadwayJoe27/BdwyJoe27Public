import Darwin
import Foundation

/// Measures the spec §9 targets on a real device. Off unless the app is launched with `-perf`; then it
/// prints the time from process start to the first frame, and frame statistics for each stretch of work.
@MainActor
final class PerformanceProbe {
    static let shared: PerformanceProbe? = ProcessInfo.processInfo.arguments.contains("-perf") ? PerformanceProbe() : nil

    private var frames: [Double] = []
    private var elapsed = 0.0
    private var launched = false
    private var phase = 0
    /// What to do at the start of each phase: the app's heaviest moments, one after another.
    private let phases: [(name: String, seconds: Double, start: (TableModel) -> Void)] = [
        ("settling", 2, { _ in }),
        ("18-column, idle", 4, { _ in }),
        ("morph to quantum numbers", 1.5, { $0.layoutKind = .quantum }),
        ("quantum numbers with guides", 4, { _ in }),
        ("filling path playing", 6, { $0.playbackSpeed = 2; $0.togglePlaying() }),
        ("morph to helix, path on", 1.5, { $0.layoutKind = .helix }),
        ("property colours, path off", 3, { $0.showFillingPath = false; $0.coloring = .property(.density) }),
    ]

    /// Call once per frame.
    func frame(deltaTime: Double, model: TableModel) {
        if !launched {
            launched = true
            report("launch to first frame: \(Int(Self.secondsSinceProcessStart() * 1000)) ms")
            phases[0].start(model)
        }
        guard phase < phases.count else { return }
        frames.append(deltaTime)
        elapsed += deltaTime
        guard elapsed >= phases[phase].seconds else { return }
        let sorted = frames.sorted()
        let average = Double(frames.count) / elapsed
        let p99 = sorted[min(sorted.count - 1, sorted.count * 99 / 100)] * 1000
        let slow = frames.filter { $0 > 1 / 55.0 }.count
        report("\(phases[phase].name): \(String(format: "%.1f fps, 99th percentile %.1f ms, worst %.1f ms", average, p99, sorted.last! * 1000)), \(slow) of \(frames.count) frames slower than 55 fps")
        frames = []
        elapsed = 0
        phase += 1
        if phase < phases.count { phases[phase].start(model) } else { report("done") }
    }

    private func report(_ text: String) {
        FileHandle.standardOutput.write(Data("PERF \(text)\n".utf8))
    }

    private static func secondsSinceProcessStart() -> Double {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return .nan }
        let start = info.kp_proc.p_starttime
        return Date().timeIntervalSince1970 - (Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000)
    }
}
