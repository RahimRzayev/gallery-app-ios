import CryptoKit
import Foundation

/// Keeps downloaded image files in a folder, so they survive an app restart.
///
/// An actor, so file access is serialised and never runs on the main thread.
actor DiskImageStore {
    private let directory: URL
    private let byteLimit: Int
    private let fileManager = FileManager()

    init(directory: URL, byteLimit: Int = 200 * 1024 * 1024) {
        self.directory = directory
        self.byteLimit = byteLimit
    }

    /// Deletes the oldest files until the folder fits its size limit. Meant to run once per launch.
    func trim() {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let files = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))) ?? []

        let oldestFirst = files
            .compactMap { file -> StoredFile? in
                guard
                    let values = try? file.resourceValues(forKeys: keys),
                    let modified = values.contentModificationDate,
                    let size = values.fileSize
                else { return nil }
                return StoredFile(url: file, modified: modified, size: size)
            }
            .sorted { $0.modified < $1.modified }

        var totalSize = oldestFirst.reduce(0) { $0 + $1.size }
        for file in oldestFirst where totalSize > byteLimit {
            try? fileManager.removeItem(at: file.url)
            totalSize -= file.size
        }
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

    private struct StoredFile {
        let url: URL
        let modified: Date
        let size: Int
    }

    /// A URL can be long and contain characters a file name cannot, so the file is named by the URL's hash.
    private func fileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: name)
    }
}
