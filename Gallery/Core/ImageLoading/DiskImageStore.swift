import CryptoKit
import Foundation

/// Keeps downloaded image files in a folder, so they survive an app restart.
///
/// An actor, so file access is serialised and never runs on the main thread.
actor DiskImageStore {
    private let directory: URL
    private let byteLimit: Int
    private let now: @Sendable () -> Date
    private let fileManager = FileManager()

    /// - Parameters:
    ///   - byteLimit: Size the folder is cut back to by `trim()`.
    ///   - now: The current time. Injected so tests can control which file counts as older.
    init(directory: URL, byteLimit: Int = 200 * 1024 * 1024, now: @escaping @Sendable () -> Date = { Date() }) {
        self.directory = directory
        self.byteLimit = byteLimit
        self.now = now
    }

    /// Deletes the least recently used files until the folder fits its size limit. Meant to run once per launch.
    func trim() {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let files = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))) ?? []

        let leastRecentlyUsedFirst = files
            .compactMap { file -> StoredFile? in
                guard
                    let values = try? file.resourceValues(forKeys: keys),
                    let modified = values.contentModificationDate,
                    let size = values.fileSize
                else { return nil }
                return StoredFile(url: file, modified: modified, size: size)
            }
            .sorted { $0.modified < $1.modified }

        var totalSize = leastRecentlyUsedFirst.reduce(0) { $0 + $1.size }
        for file in leastRecentlyUsedFirst where totalSize > byteLimit {
            // Only count the space as freed when the file is really gone.
            if (try? fileManager.removeItem(at: file.url)) != nil {
                totalSize -= file.size
            }
        }
    }

    /// The stored bytes for `url`, or `nil` when nothing was stored for it.
    /// Reading counts as use: the file is stamped with the current time, so `trim()` keeps it longer.
    func data(for url: URL) -> Data? {
        let file = fileURL(for: url)
        guard let data = try? Data(contentsOf: file) else { return nil }

        markAsUsed(file)
        return data
    }

    /// Stores `data` for `url`. Storing is best effort: a full disk must not fail an image load.
    func store(_ data: Data, for url: URL) {
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = fileURL(for: url)
        try? data.write(to: file, options: .atomic)
        markAsUsed(file)
    }

    /// The file's modification date doubles as its "last used" time.
    private func markAsUsed(_ file: URL) {
        try? fileManager.setAttributes([.modificationDate: now()], ofItemAtPath: file.path)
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
