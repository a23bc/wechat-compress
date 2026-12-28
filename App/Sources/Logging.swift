import Foundation

struct LogEntry: Codable {
    let ts: Double
    let level: String
    let message: String
}

final class LogCenter {
    static let shared = LogCenter()
    private let lock = NSLock()
    private var entries: [LogEntry] = []
    private let cap = 500

    func log(_ message: String, level: String = "info") {
        let e = LogEntry(ts: Date().timeIntervalSince1970, level: level, message: message)
        lock.lock()
        entries.append(e)
        if entries.count > cap { entries.removeFirst(entries.count - cap) }
        lock.unlock()
        print("[" + level + "] " + message)
    }

    func tail(_ n: Int) -> [LogEntry] {
        lock.lock()
        defer { lock.unlock() }
        return Array(entries.suffix(max(0, n)))
    }
}
