import Foundation
@testable import Gallery

/// Records which pictures it was asked to keep, one set per call.
actor ImageKeeperSpy: ImageKeeping {
    private(set) var keptSets: [Set<URL>] = []

    func keepOnly(_ urls: [URL]) async {
        keptSets.append(Set(urls))
    }

    /// Returns once at least `count` calls have arrived.
    func waitForCalls(_ count: Int) async {
        while keptSets.count < count, !Task.isCancelled {
            await Task.yield()
        }
    }
}
