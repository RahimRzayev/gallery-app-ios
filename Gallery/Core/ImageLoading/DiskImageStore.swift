import CryptoKit
import Foundation

/// Keeps downloaded image files in a folder, so they survive an app restart.
///
/// There are two folders. The cache holds every downloaded image and may lose any of them: `trim()`
/// cuts it back, and the system clears it when the device runs short of space. The kept folder holds
/// the few images that must stay, and only `releaseKept(except:)` takes anything out of it.
///
/// An actor, so file access is serialised and never runs on the main thread.
actor DiskImageStore {
    private let directory: URL
    private let keptDirectory: URL
    private let byteLimit: Int
    private let now: @Sendable () -> Date
    private let fileManager = FileManager()

    /// - Parameters:
    ///   - directory: The cache folder.
    ///   - keptDirectory: The folder for kept files. It must be one the system never clears.
    ///   - byteLimit: Size the cache folder is cut back to by `trim()`. Kept files do not count.
    ///   - now: The current time. Injected so tests can control which file counts as older.
    init(
        directory: URL,
        keptDirectory: URL,
        byteLimit: Int = 200 * 1024 * 1024,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.directory = directory
        self.keptDirectory = keptDirectory
        self.byteLimit = byteLimit
        self.now = now
    }

    /// Deletes the least recently used files until the cache folder fits its size limit. Meant to run once per launch.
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
        if let kept = try? Data(contentsOf: keptFileURL(for: url)) {
            return kept
        }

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

    // MARK: - Kept files

    /// Moves the stored file for `url` out of the cache into the kept folder.
    /// - Returns: Whether a kept file for `url` exists afterwards. False when nothing was stored for it.
    func keep(_ url: URL) -> Bool {
        let kept = keptFileURL(for: url)
        if fileManager.fileExists(atPath: kept.path) {
            return true
        }

        createKeptDirectory()
        return (try? fileManager.moveItem(at: fileURL(for: url), to: kept)) != nil
    }

    /// Keeps `data` as the file for `url`. Best effort, like `store`.
    func keep(_ data: Data, for url: URL) {
        createKeptDirectory()
        try? data.write(to: keptFileURL(for: url), options: .atomic)
    }

    /// Hands every kept file that does not belong to one of `urls` back to the cache.
    ///
    /// Back to the cache and not deleted: a photo un-hearted by mistake can be hearted again offline.
    /// From there the file goes the way of every cached file.
    func releaseKept(except urls: [URL]) {
        let namesToKeep = Set(urls.map(fileName))
        let files = (try? fileManager.contentsOfDirectory(at: keptDirectory, includingPropertiesForKeys: nil)) ?? []

        for file in files where !namesToKeep.contains(file.lastPathComponent) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let cached = directory.appending(path: file.lastPathComponent)
            if (try? fileManager.moveItem(at: file, to: cached)) != nil {
                markAsUsed(cached)
            } else {
                // The cache already has this file, or cannot take it. Either way the kept copy must go.
                try? fileManager.removeItem(at: file)
            }
        }
    }

    private func createKeptDirectory() {
        guard !fileManager.fileExists(atPath: keptDirectory.path) else { return }

        try? fileManager.createDirectory(at: keptDirectory, withIntermediateDirectories: true)
        // The files can be downloaded again, so they have no place in the device backup.
        var folder = keptDirectory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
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

    private func fileURL(for url: URL) -> URL {
        directory.appending(path: fileName(for: url))
    }

    private func keptFileURL(for url: URL) -> URL {
        keptDirectory.appending(path: fileName(for: url))
    }

    /// A URL can be long and contain characters a file name cannot, so the file is named by the URL's hash.
    private func fileName(for url: URL) -> String {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
