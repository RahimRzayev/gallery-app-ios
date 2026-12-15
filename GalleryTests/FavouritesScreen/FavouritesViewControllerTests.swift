@testable import Gallery
import Testing
import UIKit

/// Checks that the screen is wired to its view model: what the view model describes reaches the grid,
/// and what a person does in the grid reaches the favourites.
@MainActor
@Suite("FavouritesViewController")
struct FavouritesViewControllerTests {
    private struct StorageFailure: Error {}

    private let repository = InMemoryFavouritesRepository(photos: Photo.samples(1...3))
    private let store: FavouritesStore

    init() {
        store = FavouritesStore(repository: repository)
    }

    private func makeSUT() -> FavouritesViewController {
        let sut = FavouritesViewController(
            viewModel: FavouritesViewModel(favourites: store, collections: store),
            imageLoader: ImageLoaderStub()
        )
        sut.loadViewIfNeeded()
        return sut
    }

    private func unavailableText(of sut: FavouritesViewController) -> String? {
        (sut.contentUnavailableConfiguration as? UIContentUnavailableConfiguration)?.text
    }

    private func photoCount(in sut: FavouritesViewController) -> Int {
        sut.collectionView.numberOfSections == 0 ? 0 : sut.collectionView.numberOfItems(inSection: 0)
    }

    @Test("the screen shows one cell per favourite")
    func showsOneCellPerFavourite() async {
        let sut = makeSUT()

        await store.load()

        #expect(photoCount(in: sut) == 3)
        #expect(sut.contentUnavailableConfiguration == nil)
    }

    @Test("with no favourites the screen says how to make one")
    func explainsAnEmptyList() async {
        let sut = makeSUT()
        await store.load()

        for id in ["1", "2", "3"] {
            await store.remove(id: id)
        }

        #expect(photoCount(in: sut) == 0)
        #expect(unavailableText(of: sut) == "No favourites yet")
    }

    @Test("favourites that cannot be read are explained in place of the grid")
    func explainsUnreadableFavourites() async {
        await repository.fail(with: StorageFailure())
        let sut = makeSUT()

        await store.load()

        #expect(unavailableText(of: sut) == "Favourites are unavailable")
    }

    @Test("tapping a favourite reports which photo it was")
    func reportsTappedPhoto() async {
        let sut = makeSUT()
        var selected: [Photo.ID] = []
        sut.onSelectPhoto = { selected.append($0) }
        await store.load()

        sut.collectionView(sut.collectionView, didSelectItemAt: IndexPath(item: 1, section: 0))

        #expect(selected == ["2"])
    }

    @Test("removing a favourite from the grid takes its cell away and forgets it in storage", .timeLimit(.minutes(1)))
    func removesAFavourite() async throws {
        let sut = makeSUT()
        await store.load()

        sut.removeFavourite(id: "2")

        await waitUntil { photoCount(in: sut) == 2 }
        await repository.waitForChanges()
        #expect(await repository.changes == [.remove("2")])
    }

    @Test("a cell offers VoiceOver what a long press offers by touch")
    func offersRemovalToVoiceOver() async throws {
        let sut = makeSUT()
        sut.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        await store.load()
        sut.view.layoutIfNeeded()

        let cell = try #require(sut.collectionView.cellForItem(at: IndexPath(item: 0, section: 0)))

        #expect(cell.accessibilityCustomActions?.map(\.name) == ["Remove from Favourites", "New Collection…"])
    }
}
