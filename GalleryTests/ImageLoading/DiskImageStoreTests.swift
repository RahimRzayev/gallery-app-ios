import Foundation
@testable import Gallery
import Testing

@Suite("DiskImageStore")
final class DiskImageStoreTests {
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "disk-image-store-tests-\(UUID().uuidString)")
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

    @Test("trimming removes the oldest files until the store fits its size limit")
    func trimRemovesOldestFiles() async {
        let sut = DiskImageStore(directory: directory, byteLimit: 25)
        await sut.store(Data(count: 10), for: first)
        await sut.store(Data(count: 10), for: second)
        await sut.store(Data(count: 10), for: third)

        await sut.trim()

        #expect(await sut.data(for: first) == nil)
        #expect(await sut.data(for: second) == Data(count: 10))
        #expect(await sut.data(for: third) == Data(count: 10))
    }

    @Test("trimming leaves a store that fits its limit untouched")
    func trimKeepsFilesWithinLimit() async {
        let sut = DiskImageStore(directory: directory, byteLimit: 25)
        await sut.store(Data(count: 10), for: first)
        await sut.store(Data(count: 10), for: second)

        await sut.trim()

        #expect(await sut.data(for: first) == Data(count: 10))
        #expect(await sut.data(for: second) == Data(count: 10))
    }

    @Test("trimming an empty store does nothing")
    func trimHandlesMissingDirectory() async {
        let sut = DiskImageStore(directory: directory, byteLimit: 25)

        await sut.trim()

        #expect(await sut.data(for: first) == nil)
    }
}
