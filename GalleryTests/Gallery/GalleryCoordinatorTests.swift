@testable import Gallery
import Testing
import UIKit

/// Checks the way from the grid into the detail screen and what the two screens owe each other.
@MainActor
@Suite("GalleryCoordinator")
struct GalleryCoordinatorTests {
    private let service = PhotoServiceStub(pages: [1: Photo.samples(1...30), 2: Photo.samples(31...60)])
    private let sut: GalleryCoordinator

    init() {
        sut = GalleryCoordinator(
            photoService: service,
            imageLoader: ImageLoaderStub(),
            favouritesStore: FavouritesStore(repository: InMemoryFavouritesRepository())
        )
        sut.start()
    }

    private var navigationController: UINavigationController? {
        sut.rootViewController as? UINavigationController
    }

    /// The grid, once it shows the first page.
    private func loadedGallery() async throws -> GalleryViewController {
        let gallery = try #require(navigationController?.viewControllers.first as? GalleryViewController)
        gallery.loadViewIfNeeded()
        await waitUntil { gallery.collectionView.numberOfSections == 1 }
        return gallery
    }

    private func photoCount(in gallery: GalleryViewController) -> Int {
        gallery.collectionView.numberOfItems(inSection: 0)
    }

    /// Taps the photo and returns the detail screen that opened, with its first page built.
    private func openDetail(
        ofPhoto id: Photo.ID,
        from gallery: GalleryViewController
    ) throws -> PhotoPagerViewController {
        gallery.onSelectPhoto?(id)
        let pager = try #require(navigationController?.viewControllers.last as? PhotoPagerViewController)
        pager.loadViewIfNeeded()
        return pager
    }

    @Test("tapping a photo opens the detail screen on that photo", .timeLimit(.minutes(1)))
    func opensTheTappedPhoto() async throws {
        let gallery = try await loadedGallery()

        let pager = try openDetail(ofPhoto: "2", from: gallery)

        #expect(pager.currentPage?.photo == Photo.sample(id: "2"))
        #expect(navigationController?.viewControllers.count == 2)
    }

    @Test("a second tap while the detail screen is opening does not open another one", .timeLimit(.minutes(1)))
    func opensOneDetailScreenPerTap() async throws {
        let gallery = try await loadedGallery()

        gallery.onSelectPhoto?("2")
        gallery.onSelectPhoto?("3")

        #expect(navigationController?.viewControllers.count == 2)
    }

    @Test("the grid follows the photo shown in detail, so it is there on the way back", .timeLimit(.minutes(1)))
    func gridFollowsTheDetailScreen() async throws {
        let gallery = try await loadedGallery()
        gallery.view.frame = CGRect(x: 0, y: 0, width: 393, height: 600)
        gallery.view.layoutIfNeeded()
        let lastPhoto = IndexPath(item: 29, section: 0)
        let grid = gallery.collectionView
        #expect(try grid.bounds.intersects(#require(grid.layoutAttributesForItem(at: lastPhoto)).frame) == false)

        _ = try openDetail(ofPhoto: "30", from: gallery)
        gallery.viewIsAppearing(false) // what UIKit calls when the grid comes back

        #expect(try grid.bounds.intersects(#require(grid.layoutAttributesForItem(at: lastPhoto)).frame))
    }

    @Test("showing one of the last photos in detail loads the next page of the grid", .timeLimit(.minutes(1)))
    func detailLoadsMoreOfTheList() async throws {
        let gallery = try await loadedGallery()

        _ = try openDetail(ofPhoto: "30", from: gallery)

        await waitUntil { photoCount(in: gallery) == 60 }
    }

    @Test("reaching the last photo in detail tries a page again that failed to load", .timeLimit(.minutes(1)))
    func lastPhotoRetriesAFailedPage() async throws {
        let gallery = try await loadedGallery()
        await service.fail(with: NetworkError.offline)
        _ = try openDetail(ofPhoto: "29", from: gallery)
        await service.waitForRequest(page: 2)
        await letStartedTasksRun()
        navigationController?.popViewController(animated: false)
        await service.fail(with: nil)

        _ = try openDetail(ofPhoto: "30", from: gallery)

        await waitUntil { photoCount(in: gallery) == 60 }
    }

    @Test("a page asked for from the detail screen still arrives when that screen has gone", .timeLimit(.minutes(1)))
    func loadOutlivesTheDetailScreen() async throws {
        let gallery = try await loadedGallery()
        await service.holdNextRequest(forPage: 2)
        weak var pager = try openDetail(ofPhoto: "30", from: gallery)
        await service.waitForRequest(page: 2)

        navigationController?.popViewController(animated: false)
        // The wait fails the test by its time limit if something still holds on to the detail screen.
        await waitUntil { pager == nil }
        await service.release(page: 2)

        await waitUntil { photoCount(in: gallery) == 60 }
    }
}
