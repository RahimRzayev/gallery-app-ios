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

    private func makeSUT() -> CoreDataFavouritesRepository {
        let clock = TickingClock()
        return CoreDataFavouritesRepository(storeURL: folder.appending(path: "Favourites.sqlite"), now: clock.now)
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
