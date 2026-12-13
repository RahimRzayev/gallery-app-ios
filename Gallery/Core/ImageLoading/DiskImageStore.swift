import Foundation

/// Keeps downloaded image files in a folder, so they survive an app restart.
actor DiskImageStore {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }
}
