import Foundation
@testable import Gallery

/// Records which pictures it was asked to keep, one set per call. Can hold its calls, so a test
/// can act while one is running.
actor ImageKeeperSpy: ImageKeeping {
    private(set) var keptSets: [Set<URL>] = []
    private var isHolding = false

    /// Makes every call wait, from the next one on, until `release()`.
    func hold() {
        isHolding = true
    }

    func release() {
        isHolding = false
    }

    func keepOnly(_ urls: [URL]) async {
        keptSets.append(Set(urls))
        while isHolding, !Task.isCancelled {
            await Task.yield()
        }
    }

    /// Returns once at least `count` calls have arrived.
    func waitForCalls(_ count: Int) async {
        while keptSets.count < count, !Task.isCancelled {
            await Task.yield()
        }
    }
}
