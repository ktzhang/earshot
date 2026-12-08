import Foundation

/// A progress fraction that only ever goes up.
///
/// A download made of several files reports each one's own 0 to 1; a row that
/// followed those literally would run backwards once per file.
final class HighWaterMark: @unchecked Sendable {
    private let lock = NSLock()
    private var highest: Double = 0

    func advance(to fraction: Double) -> Double {
        lock.lock()
        defer { lock.unlock() }
        highest = max(highest, fraction)
        return highest
    }
}
