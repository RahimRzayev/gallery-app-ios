@testable import Gallery
import Testing
import UIKit

/// Checks the way from the favourites into the detail screen, and what un-hearting a photo there does.
@MainActor
@Suite("FavouritesCoordinator")
struct FavouritesCoordinatorTests {
    private let store = FavouritesStore(repository: InMemoryFavouritesRepository(photos: Photo.samples(1...3)))
    private let sut: FavouritesCoordinator

    init() {
        sut = FavouritesCoordinator(imageLoader: ImageLoaderStub(), favouritesStore: store)
        sut.start()
    }

    private var navigationController: UINavigationController? {
        sut.rootViewController as? UINavigationController
    }

    /// The favourites screen, once it shows what storage holds.
    private func loadedFavourites() async throws -> FavouritesViewController {
        let favourites = try #require(navigationController?.viewControllers.first as? FavouritesViewController)
        favourites.loadViewIfNeeded()
        await store.load()
        return favourites
    }

    private func openDetail(
        ofPhoto id: Photo.ID,
        from favourites: FavouritesViewController
    ) throws -> PhotoPagerViewController {
        favourites.onSelectPhoto?(id)
        let pager = try #require(navigationController?.viewControllers.last as? PhotoPagerViewController)
        pager.loadViewIfNeeded()
        return pager
    }

    @Test("tapping a favourite opens the detail screen on that photo")
    func opensTheTappedPhoto() async throws {
        let favourites = try await loadedFavourites()

        let pager = try openDetail(ofPhoto: "2", from: favourites)

        #expect(pager.currentPage?.photo == Photo.sample(id: "2"))
        #expect(navigationController?.viewControllers.count == 2)
    }

    @Test("the grid follows the favourite shown in detail, so it is there on the way back")
    func gridFollowsTheDetailScreen() async throws {
        // More favourites than fit on one screen.
        let manyFavourites = FavouritesStore(repository: InMemoryFavouritesRepository(photos: Photo.samples(1...30)))
        let coordinator = FavouritesCoordinator(imageLoader: ImageLoaderStub(), favouritesStore: manyFavourites)
        coordinator.start()
        let navigationController = try #require(coordinator.rootViewController as? UINavigationController)
        let favourites = try #require(navigationController.viewControllers.first as? FavouritesViewController)
        favourites.view.frame = CGRect(x: 0, y: 0, width: 393, height: 600)
        await manyFavourites.load()
        favourites.view.layoutIfNeeded()
        let lastPhoto = IndexPath(item: 29, section: 0)
        let grid = favourites.collectionView
        #expect(try grid.bounds.intersects(#require(grid.layoutAttributesForItem(at: lastPhoto)).frame) == false)

        favourites.onSelectPhoto?("30")
        (navigationController.viewControllers.last as? PhotoPagerViewController)?.loadViewIfNeeded()
        favourites.viewIsAppearing(false) // what UIKit calls when the grid comes back

        #expect(try grid.bounds.intersects(#require(grid.layoutAttributesForItem(at: lastPhoto)).frame))
    }

    @Test("a second tap while the detail screen is opening does not open another one")
    func opensOneDetailScreenPerTap() async throws {
        let favourites = try await loadedFavourites()

        favourites.onSelectPhoto?("2")
        favourites.onSelectPhoto?("3")

        #expect(navigationController?.viewControllers.count == 2)
    }

    @Test("a photo un-hearted in detail leaves the grid behind but keeps its place among the pages")
    func unheartedPhotoKeepsItsPage() async throws {
        let favourites = try await loadedFavourites()
        let pager = try openDetail(ofPhoto: "2", from: favourites)
        let page = try #require(pager.currentPage)
        let pageController = try #require(pager.children.first as? UIPageViewController)

        await store.remove(id: "2")

        #expect(favourites.collectionView.numberOfItems(inSection: 0) == 2)
        let next = pager.pageViewController(pageController, viewControllerAfter: page)
        let previous = pager.pageViewController(pageController, viewControllerBefore: page)
        #expect((next as? PhotoDetailViewController)?.photo == Photo.sample(id: "3"))
        #expect((previous as? PhotoDetailViewController)?.photo == Photo.sample(id: "1"))
    }
}
