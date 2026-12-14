import Foundation
@testable import Gallery
import Testing
import UIKit

/// Checks that the row of collections and the menu of a photo are wired to the view model.
@MainActor
@Suite("FavouritesViewController collections")
struct FavouritesViewControllerCollectionsTests {
    private let nature = PhotoCollection(id: UUID(), name: "Nature", photoIDs: ["1", "3"])
    private let people = PhotoCollection(id: UUID(), name: "People")
    private let repository: InMemoryFavouritesRepository
    private let store: FavouritesStore
    private let sut: FavouritesViewController

    /// Favourites "1", "2", "3"; Nature holds "1" and "3", People is empty. The screen is laid out at an iPhone's size.
    init() async {
        repository = InMemoryFavouritesRepository(photos: Photo.samples(1...3), collections: [nature, people])
        store = FavouritesStore(repository: repository)
        sut = FavouritesViewController(
            viewModel: FavouritesViewModel(favourites: store, collections: store),
            imageLoader: ImageLoaderStub()
        )
        sut.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        await store.load()
        sut.view.layoutIfNeeded()
    }

    private var chipTitles: [String?] {
        sut.view.layoutIfNeeded()
        return (sut.chipsView?.chips ?? []).map { $0.configuration?.title ?? $0.accessibilityLabel }
    }

    private var selectedChipTitles: [String?] {
        sut.view.layoutIfNeeded()
        return (sut.chipsView?.chips ?? [])
            .filter { $0.accessibilityTraits.contains(.selected) }
            .map { $0.configuration?.title }
    }

    private var photoCount: Int {
        sut.collectionView.numberOfSections == 0 ? 0 : sut.collectionView.numberOfItems(inSection: 0)
    }

    private func tapChip(at index: Int) throws {
        sut.view.layoutIfNeeded()
        let chips = try #require(sut.chipsView?.chips)
        try #require(chips.indices.contains(index))
        chips[index].sendActions(for: .primaryActionTriggered)
    }

    /// The titles in a menu, with the titles of a submenu listed after its own.
    private func titles(in menu: UIMenu) -> [String] {
        menu.children.flatMap { element -> [String] in
            guard let submenu = element as? UIMenu else { return [element.title] }

            return (submenu.title.isEmpty ? [] : [submenu.title]) + titles(in: submenu)
        }
    }

    private func action(titled title: String, in menu: UIMenu) -> UIAction? {
        for element in menu.children {
            if let action = element as? UIAction, action.title == title {
                return action
            }
            if let submenu = element as? UIMenu, let found = action(titled: title, in: submenu) {
                return found
            }
        }
        return nil
    }

    @Test("above the photos is a row with \"All\", every collection and a button for a new one; \"All\" is chosen")
    func showsTheRowOfCollections() {
        #expect(chipTitles == ["All", "Nature", "People", "New Collection"])
        #expect(selectedChipTitles == ["All"])
        #expect(photoCount == 3)
    }

    @Test("a tap on a collection shows its photos and marks it as chosen; a tap on \"All\" shows every favourite")
    func choosesACollection() throws {
        try tapChip(at: 1)
        #expect(photoCount == 2)
        #expect(selectedChipTitles == ["Nature"])

        try tapChip(at: 0)
        #expect(photoCount == 3)
        #expect(selectedChipTitles == ["All"])
    }

    @Test("an empty collection says so behind the grid, and the row of collections stays in reach")
    func keepsTheRowOverAnEmptyCollection() throws {
        try tapChip(at: 2)

        #expect(photoCount == 0)
        #expect(sut.contentUnavailableConfiguration == nil, "nothing may cover the row")
        let message = try #require(sut.collectionView.backgroundView as? UIContentUnavailableView)
        #expect((message.configuration as? UIContentUnavailableConfiguration)?.text == "No photos in “People”")
        #expect(chipTitles == ["All", "Nature", "People", "New Collection"])
        #expect(sut.collectionView.numberOfSections == 1, "the row is the header of the photos' section")
        let headers = sut.collectionView.visibleSupplementaryViews(
            ofKind: UICollectionView.elementKindSectionHeader
        )
        #expect(headers.count == 1)

        try tapChip(at: 0)
        #expect(photoCount == 3)
        #expect(sut.collectionView.backgroundView == nil)
    }

    @Test("with no favourites there is no row, only the hint how to make one")
    func hidesTheRowWithoutFavourites() async {
        for id in ["1", "2", "3"] {
            await store.remove(id: id)
        }

        #expect(sut.collectionView.numberOfSections == 0)
        let covering = sut.contentUnavailableConfiguration as? UIContentUnavailableConfiguration
        #expect(covering?.text == "No favourites yet")
    }

    @Test("a new collection appears in the row; so does a new name; a deleted one leaves", .timeLimit(.minutes(1)))
    func followsChangesToTheCollections() async {
        sut.createCollection(named: "Animals")
        await waitUntil { chipTitles == ["All", "Nature", "People", "Animals", "New Collection"] }

        sut.renameCollection(id: people.id, to: "Family")
        await waitUntil { chipTitles == ["All", "Nature", "Family", "Animals", "New Collection"] }

        sut.deleteCollection(id: nature.id)
        await waitUntil { chipTitles == ["All", "Family", "Animals", "New Collection"] }
        #expect(photoCount == 3, "the photos of a deleted collection stay favourites")
    }

    @Test("the menu of a photo lists the collections, ticks those it is in, and offers a new one and removal")
    func offersCollectionsInThePhotoMenu() throws {
        let menu = sut.makeMenu(forPhotoWithID: "1")

        #expect(
            titles(in: menu) == ["Collections", "Nature", "People", "New Collection…", "Remove from Favourites"]
        )
        #expect(action(titled: "Nature", in: menu)?.state == .on)
        #expect(action(titled: "People", in: menu)?.state == .off)
    }

    @Test(
        "the menu puts a photo into a collection it is not in and takes it out of one it is in",
        .timeLimit(.minutes(1))
    )
    func togglesMembershipFromTheMenu() async throws {
        let menu = sut.makeMenu(forPhotoWithID: "1")

        try #require(action(titled: "People", in: menu)).performWithSender(nil, target: nil)
        try #require(action(titled: "Nature", in: menu)).performWithSender(nil, target: nil)
        await repository.waitForChanges(2)

        #expect(
            await repository.changes
                == [.addPhoto("1", toCollection: people.id), .removePhoto("1", fromCollection: nature.id)]
        )
    }

    @Test("a collection made for a photo holds that photo", .timeLimit(.minutes(1)))
    func createsACollectionForAPhoto() async throws {
        sut.createCollection(named: "Trips", holding: "2")
        await repository.waitForChanges(2)

        #expect(try await repository.allCollections().last?.name == "Trips")
        #expect(try await repository.allCollections().last?.photoIDs == ["2"])
    }

    @Test("a cell offers VoiceOver the same choices by name, and they follow the collections", .timeLimit(.minutes(1)))
    func offersCollectionsToVoiceOver() async throws {
        func actionNames() -> [String] {
            sut.view.layoutIfNeeded()
            let cell = sut.collectionView.cellForItem(at: IndexPath(item: 0, section: 0))
            return (cell?.accessibilityCustomActions ?? []).map(\.name)
        }
        #expect(
            actionNames()
                == ["Remove from Favourites", "Remove from “Nature”", "Add to “People”", "New Collection…"]
        )

        sut.addPhoto(id: "1", toCollection: people.id)

        await waitUntil {
            actionNames()
                == ["Remove from Favourites", "Remove from “Nature”", "Remove from “People”", "New Collection…"]
        }
    }

    @Test("choosing a chip or sorting a photo restyles the chips that are there", .timeLimit(.minutes(1)))
    func keepsTheChipsThatStay() async throws {
        sut.view.layoutIfNeeded()
        let before = try #require(sut.chipsView?.chips)

        try tapChip(at: 1)
        sut.addPhoto(id: "3", toCollection: people.id)
        await waitUntil { store.collections.last?.photoIDs.contains("3") == true }
        sut.view.layoutIfNeeded()

        let after = try #require(sut.chipsView?.chips)
        #expect(after.count == before.count)
        #expect(zip(before, after).allSatisfy { $0 === $1 }, "a replaced chip loses VoiceOver's place")
        #expect(selectedChipTitles == ["Nature"])
    }

    @Test("VoiceOver can rename and delete a collection from its chip; \"All\" and \"+\" offer neither")
    func offersChipActionsToVoiceOver() throws {
        sut.view.layoutIfNeeded()
        let chips = try #require(sut.chipsView?.chips)

        let names = chips.map { ($0.accessibilityCustomActions ?? []).map(\.name) }
        #expect(names == [[], ["Rename", "Delete Collection"], ["Rename", "Delete Collection"], []])
    }
}
