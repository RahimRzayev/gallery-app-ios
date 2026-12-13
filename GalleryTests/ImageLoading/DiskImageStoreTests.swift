import Foundation
@testable import Gallery
import os
import Testing

@Suite("DiskImageStore")
final class DiskImageStoreTests {
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "disk-image-store-tests-\(UUID().uuidString)")
    /// A clock the test moves by hand, so "older" and "newer" never depend on how fast the test runs.
    private let clock = OSAllocatedUnfairLock(initialState: Date(timeIntervalSince1970: 1_000_000))
    private let first: URL
    private let second: URL
    private let third: URL

    init() throws {
        first = try #require(URL(string: "https://images.example.com/1"))
        second = try #require(URL(string: "https://images.example.com/2"))
        third = try #require(URL(string: "https://images.example.com/3"))
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeSUT(byteLimit: Int) -> DiskImageStore {
        DiskImageStore(directory: directory, byteLimit: byteLimit) { [clock] in clock.withLock { $0 } }
    }

    private func advanceClock() {
        clock.withLock { $0 += 60 }
    }

    @Test("trimming removes the files stored longest ago until the store fits its size limit")
    func trimRemovesOldestFiles() async {
        let sut = makeSUT(byteLimit: 25)
        await sut.store(Data(count: 10), for: first)
        advanceClock()
        await sut.store(Data(count: 10), for: second)
        advanceClock()
        await sut.store(Data(count: 10), for: third)

        await sut.trim()

        #expect(await sut.data(for: first) == nil)
        #expect(await sut.data(for: second) == Data(count: 10))
        #expect(await sut.data(for: third) == Data(count: 10))
    }

    @Test("reading a file counts as using it, so trimming removes the least recently used file instead")
    func trimKeepsRecentlyReadFiles() async {
        let sut = makeSUT(byteLimit: 25)
        await sut.store(Data(count: 10), for: first)
        advanceClock()
        await sut.store(Data(count: 10), for: second)
        advanceClock()
        await sut.store(Data(count: 10), for: third)
        advanceClock()
        _ = await sut.data(for: first)

        await sut.trim()

        #expect(await sut.data(for: first) == Data(count: 10))
        #expect(await sut.data(for: second) == nil)
        #expect(await sut.data(for: third) == Data(count: 10))
    }

    @Test("trimming leaves a store that fits its limit untouched")
    func trimKeepsFilesWithinLimit() async {
        let sut = makeSUT(byteLimit: 25)
        await sut.store(Data(count: 10), for: first)
        advanceClock()
        await sut.store(Data(count: 10), for: second)

        await sut.trim()

        #expect(await sut.data(for: first) == Data(count: 10))
        #expect(await sut.data(for: second) == Data(count: 10))
    }
}
