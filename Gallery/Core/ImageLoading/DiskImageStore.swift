import CryptoKit
import Foundation

/// Keeps downloaded image files in a folder, so they survive an app restart.
///
/// An actor, so file access is serialised and never runs on the main thread.
actor DiskImageStore {
    private let directory: URL
    private let fileManager = FileManager()

    init(directory: URL) {
        self.directory = directory
    }

    /// The stored bytes for `url`, or `nil` when nothing was stored for it.
    func data(for url: URL) -> Data? {
        try? Data(contentsOf: fileURL(for: url))
    }

    /// Stores `data` for `url`. Storing is best effort: a full disk must not fail an image load.
    func store(_ data: Data, for url: URL) {
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: fileURL(for: url), options: .atomic)
    }

    /// A URL can be long and contain characters a file name cannot, so the file is named by the URL's hash.
    private func fileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: name)
    }
}
