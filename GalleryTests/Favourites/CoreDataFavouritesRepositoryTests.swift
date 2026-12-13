import Foundation
@testable import Gallery
import Testing

/// Runs against real Core Data, each test on its own database file in a temporary folder.
@Suite("CoreDataFavouritesRepository")
final class CoreDataFavouritesRepositoryTests {
    private let folder = URL.temporaryDirectory.appending(path: "favourites-tests-\(UUID().uuidString)")

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private func makeSUT() -> CoreDataFavouritesRepository {
        CoreDataFavouritesRepository(storeURL: folder.appending(path: "Favourites.sqlite"))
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
}
