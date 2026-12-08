import Foundation

/// Earshot's own folder in Application Support, where everything it downloads
/// or keeps for itself lives.
enum AppSupport {
    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Earshot")
    }
}
