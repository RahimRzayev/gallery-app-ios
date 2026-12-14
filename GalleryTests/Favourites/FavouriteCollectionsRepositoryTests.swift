import Foundation
@testable import Gallery
import Testing

/// The rules of collections, checked against both repositories: the Core Data one the app uses
/// and the in-memory one the other tests use in its place. A rule the two disagreed on would make
/// every test built on the in-memory one prove nothing about the app.
@Suite("FavouriteCollectionsRepository")
final class FavouriteCollectionsRepositoryTests {
    enum Kind: CaseIterable, CustomTestStringConvertible {
        case coreData
        case inMemory

        var testDescription: String {
            switch self {
            case .coreData: "Core Data"
            case .inMemory: "in memory"
            }
        }
    }

    typealias Repository = any FavouritesRepository & FavouriteCollectionsRepository

    private let folder = URL.temporaryDirectory.appending(path: "collections-tests-\(UUID().uuidString)")
    private let nature = UUID()
    private let people = UUID()

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    private func makeSUT(_ kind: Kind) -> Repository {
        switch kind {
        case .coreData:
            CoreDataFavouritesRepository(storeURL: folder.appending(path: "Favourites.sqlite"), now: TickingClock().now)
        case .inMemory:
            InMemoryFavouritesRepository()
        }
    }

    /// A repository holding favourites "1" and "2", and the collections Nature and People, both empty.
    private func makeFilledSUT(_ kind: Kind) async throws -> Repository {
        let sut = makeSUT(kind)
        try await sut.add(Photo.sample(id: "1"))
        try await sut.add(Photo.sample(id: "2"))
        try await sut.createCollection(id: nature, name: "Nature")
        try await sut.createCollection(id: people, name: "People")
        return sut
    }

    @Test("new collections are empty and listed in the order they were created", arguments: Kind.allCases)
    func listsCollectionsInOrderOfCreation(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)

        #expect(
            try await sut.allCollections() == [
                PhotoCollection(id: nature, name: "Nature"),
                PhotoCollection(id: people, name: "People")
            ]
        )
    }

    @Test("two collections may have the same name", arguments: Kind.allCases)
    func allowsEqualNames(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        let second = UUID()

        try await sut.createCollection(id: second, name: "Nature")

        #expect(try await sut.allCollections().map(\.name) == ["Nature", "People", "Nature"])
    }

    @Test("creating a collection again under the same id keeps the first", arguments: Kind.allCases)
    func keepsTheFirstOfTwoWithOneID(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        try await sut.addPhoto(id: "1", toCollection: nature)

        try await sut.createCollection(id: nature, name: "Other")

        #expect(try await sut.allCollections().first == PhotoCollection(id: nature, name: "Nature", photoIDs: ["1"]))
    }

    @Test("a renamed collection keeps its place and its photos", arguments: Kind.allCases)
    func renames(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        try await sut.addPhoto(id: "1", toCollection: nature)

        try await sut.renameCollection(id: nature, to: "Outdoors")

        #expect(
            try await sut.allCollections() == [
                PhotoCollection(id: nature, name: "Outdoors", photoIDs: ["1"]),
                PhotoCollection(id: people, name: "People")
            ]
        )
    }

    @Test("a favourite can be in several collections", arguments: Kind.allCases)
    func putsAPhotoIntoSeveralCollections(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)

        try await sut.addPhoto(id: "1", toCollection: nature)
        try await sut.addPhoto(id: "1", toCollection: people)
        try await sut.addPhoto(id: "2", toCollection: nature)
        try await sut.addPhoto(id: "2", toCollection: nature)

        #expect(
            try await sut.allCollections() == [
                PhotoCollection(id: nature, name: "Nature", photoIDs: ["1", "2"]),
                PhotoCollection(id: people, name: "People", photoIDs: ["1"])
            ]
        )
    }

    @Test(
        "a photo taken out of a collection stays a favourite and stays in its other collections",
        arguments: Kind.allCases
    )
    func takesAPhotoOutOfOneCollection(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        try await sut.addPhoto(id: "1", toCollection: nature)
        try await sut.addPhoto(id: "1", toCollection: people)

        try await sut.removePhoto(id: "1", fromCollection: nature)

        #expect(try await sut.allCollections().map(\.photoIDs) == [[], ["1"]])
        #expect(try await sut.allFavourites().map(\.id) == ["2", "1"])
    }

    @Test("deleting a collection keeps its photos as favourites", arguments: Kind.allCases)
    func deletingACollectionKeepsTheFavourites(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        try await sut.addPhoto(id: "1", toCollection: nature)

        try await sut.deleteCollection(id: nature)

        #expect(try await sut.allCollections() == [PhotoCollection(id: people, name: "People")])
        #expect(try await sut.allFavourites().map(\.id) == ["2", "1"])
    }

    @Test(
        "a photo that stops being a favourite leaves every collection, and comes back in none",
        arguments: Kind.allCases
    )
    func removedFavouriteLeavesItsCollections(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        try await sut.addPhoto(id: "1", toCollection: nature)
        try await sut.addPhoto(id: "1", toCollection: people)
        try await sut.addPhoto(id: "2", toCollection: nature)

        try await sut.remove(id: "1")
        #expect(try await sut.allCollections().map(\.photoIDs) == [["2"], []])

        try await sut.add(Photo.sample(id: "1"))
        #expect(try await sut.allCollections().map(\.photoIDs) == [["2"], []])
    }

    @Test("adding a photo that is already a favourite keeps it in its collections", arguments: Kind.allCases)
    func addingAFavouriteAgainKeepsItsCollections(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        try await sut.addPhoto(id: "1", toCollection: nature)

        try await sut.add(Photo.sample(id: "1"))

        #expect(try await sut.allCollections().first?.photoIDs == ["1"])
        #expect(try await sut.allFavourites().map(\.id) == ["2", "1"])
    }

    @Test(
        "a change that names a missing collection or a photo that is no favourite changes nothing",
        arguments: Kind.allCases
    )
    func ignoresWhatIsNotThere(_ kind: Kind) async throws {
        let sut = try await makeFilledSUT(kind)
        let missing = UUID()

        try await sut.addPhoto(id: "not a favourite", toCollection: nature)
        try await sut.addPhoto(id: "1", toCollection: missing)
        try await sut.removePhoto(id: "1", fromCollection: missing)
        try await sut.removePhoto(id: "2", fromCollection: nature)
        try await sut.renameCollection(id: missing, to: "Nothing")
        try await sut.deleteCollection(id: missing)

        #expect(
            try await sut.allCollections() == [
                PhotoCollection(id: nature, name: "Nature"),
                PhotoCollection(id: people, name: "People")
            ]
        )
    }
}
