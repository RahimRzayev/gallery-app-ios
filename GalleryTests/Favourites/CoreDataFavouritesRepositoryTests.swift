import Foundation
@testable import Gallery
import os
import Testing

/// Runs against real Core Data, each test on its own database file in a temporary folder.
@Suite("CoreDataFavouritesRepository")
final class CoreDataFavouritesRepositoryTests {
    private let folder = URL.temporaryDirectory.appending(path: "favourites-tests-\(UUID().uuidString)")

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private func makeSUT(
        now: @escaping @Sendable () -> Date = TickingClock().now
    ) -> CoreDataFavouritesRepository {
        CoreDataFavouritesRepository(storeURL: folder.appending(path: "Favourites.sqlite"), now: now)
    }

    @Test("a photo added to favourites is among the favourites")
    func addedPhotoIsAFavourite() async throws {
        let sut = makeSUT()

        try await sut.add(Photo.sample(id: "1"))

        #expect(try await sut.allFavourites() == [Photo.sample(id: "1")])
    }

    @Test("adding a photo that is already a favourite changes nothing")
    func addingTwiceKeepsOne() async throws {
        let sut = makeSUT()
        try await sut.add(Photo.sample(id: "1"))

        try await sut.add(Photo.sample(id: "1"))

        #expect(try await sut.allFavourites() == [Photo.sample(id: "1")])
    }

    @Test("favourites added at the same moment are listed in a fixed order, by id")
    func breaksTiesByID() async throws {
        let moment = Date(timeIntervalSinceReferenceDate: 0)
        let sut = makeSUT(now: { moment })

        for id in ["b", "c", "a"] {
            try await sut.add(Photo.sample(id: id))
        }

        #expect(try await sut.allFavourites().map(\.id) == ["a", "b", "c"])
    }

    @Test("adding a favourite again keeps its place in the list")
    func addingAgainKeepsItsPlace() async throws {
        let sut = makeSUT()
        try await sut.add(Photo.sample(id: "1"))
        try await sut.add(Photo.sample(id: "2"))

        try await sut.add(Photo.sample(id: "1"))

        #expect(try await sut.allFavourites().map(\.id) == ["2", "1"])
    }

    @Test("two repositories on the same database keep a photo once between them")
    func repositoriesShareTheUniqueRule() async throws {
        let first = makeSUT()
        let second = makeSUT()
        // Both are open before either writes, so neither can know what the other is about to add.
        _ = try await (first.favouriteIDs(), second.favouriteIDs())

        async let firstAdd: Void = first.add(Photo.sample(id: "1"))
        async let secondAdd: Void = second.add(Photo.sample(id: "1"))
        _ = try await (firstAdd, secondAdd)

        #expect(try await makeSUT().allFavourites() == [Photo.sample(id: "1")])
    }

    @Test("favourites are listed with the one added last first")
    func listsNewestFirst() async throws {
        let sut = makeSUT()

        for id in ["1", "2", "3"] {
            try await sut.add(Photo.sample(id: id))
        }

        #expect(try await sut.allFavourites().map(\.id) == ["3", "2", "1"])
    }

    @Test("a removed photo is no longer a favourite")
    func removedPhotoIsGone() async throws {
        let sut = makeSUT()
        try await sut.add(Photo.sample(id: "1"))
        try await sut.add(Photo.sample(id: "2"))

        try await sut.remove(id: "1")

        #expect(try await sut.allFavourites() == [Photo.sample(id: "2")])
    }

    @Test("removing a photo that is not a favourite changes nothing")
    func removingAStrangerChangesNothing() async throws {
        let sut = makeSUT()
        try await sut.add(Photo.sample(id: "1"))

        try await sut.remove(id: "2")

        #expect(try await sut.allFavourites() == [Photo.sample(id: "1")])
    }

    @Test("the ids of the favourites can be asked for on their own")
    func reportsFavouriteIDs() async throws {
        let sut = makeSUT()
        #expect(try await sut.favouriteIDs().isEmpty)

        try await sut.add(Photo.sample(id: "1"))
        try await sut.add(Photo.sample(id: "2"))
        try await sut.remove(id: "1")

        #expect(try await sut.favouriteIDs() == ["2"])
    }

    @Test("favourites are still there when the database is opened again")
    func survivesReopening() async throws {
        try await makeSUT().add(Photo.sample(id: "1"))

        let reopened = makeSUT()

        #expect(try await reopened.allFavourites() == [Photo.sample(id: "1")])
    }

    @Test("a photo comes back exactly as it was stored, whether or not it has the optional texts")
    func keepsEveryField() async throws {
        let sut = makeSUT()
        let bare = Photo(
            id: "bare",
            title: nil,
            description: nil,
            size: Photo.PixelSize(width: 4000, height: 6000),
            placeholderColorHex: nil,
            imageURLs: Photo.ImageURLs(
                thumbnail: try #require(URL(string: "https://images.example.com/bare?w=200")),
                small: try #require(URL(string: "https://images.example.com/bare?w=400")),
                regular: try #require(URL(string: "https://images.example.com/bare?w=1080")),
                full: try #require(URL(string: "https://images.example.com/bare"))
            ),
            author: Photo.Author(name: "Ada Lovelace", username: "ada"),
            likes: 12
        )
        let described = Photo(
            id: "described",
            title: "A lighthouse at dusk",
            description: "Taken on the north coast.",
            size: bare.size,
            placeholderColorHex: "#0c2a40",
            imageURLs: bare.imageURLs,
            author: bare.author,
            likes: 0
        )

        try await sut.add(bare)
        try await sut.add(described)

        #expect(try await sut.allFavourites() == [described, bare])
    }

    @Test("when the database file is damaged, every call reports the failure instead of crashing")
    func damagedDatabaseFails() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not a database".utf8).write(to: folder.appending(path: "Favourites.sqlite"))
        let sut = makeSUT()

        await #expect(throws: (any Error).self) { try await sut.allFavourites() }
        await #expect(throws: (any Error).self) { try await sut.favouriteIDs() }
        await #expect(throws: (any Error).self) { try await sut.add(Photo.sample(id: "1")) }
        await #expect(throws: (any Error).self) { try await sut.remove(id: "1") }
    }
}

/// A clock for tests: every reading is one second later than the one before.
private final class TickingClock: Sendable {
    private let seconds = OSAllocatedUnfairLock(initialState: 0.0)

    @Sendable
    func now() -> Date {
        Date(timeIntervalSinceReferenceDate: seconds.withLock { seconds in
            seconds += 1
            return seconds
        })
    }
}
