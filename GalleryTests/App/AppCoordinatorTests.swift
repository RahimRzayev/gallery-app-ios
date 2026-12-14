@testable import Gallery
import Testing
import UIKit

@MainActor
@Suite("AppCoordinator")
struct AppCoordinatorTests {
    private struct StorageFailure: Error {}

    private let window = WindowSpy()
    private let favouritesRepository = InMemoryFavouritesRepository()
    private let sut: AppCoordinator

    /// Swift Testing creates a fresh suite value for every test, so each one starts from a clean window.
    init() {
        sut = AppCoordinator(
            window: window,
            dependencies: AppDependencies(
                photoService: PhotoServiceStub(),
                imageLoader: ImageLoaderStub(),
                favouritesRepository: favouritesRepository
            )
        )
        sut.start()
    }

    @Test("start shows a tab bar as the window root")
    func startShowsTabBar() {
        #expect(window.rootViewController is UITabBarController)
    }

    @Test("start puts the window on screen, once")
    func startMakesWindowVisible() {
        #expect(window.makeKeyAndVisibleCallCount == 1)
    }

    @Test("start reads the favourites and their collections from storage", .timeLimit(.minutes(1)))
    func startLoadsFavourites() async {
        await favouritesRepository.waitForCalls(2)

        #expect(await favouritesRepository.calls == [.allFavourites, .allCollections])
    }

    @Test("the Favourites tab lists the favourites that were read at start", .timeLimit(.minutes(1)))
    func favouritesTabShowsStoredFavourites() async throws {
        let app = AppCoordinator(
            window: WindowSpy(),
            dependencies: AppDependencies(
                photoService: PhotoServiceStub(),
                imageLoader: ImageLoaderStub(),
                favouritesRepository: InMemoryFavouritesRepository(photos: Photo.samples(1...2))
            )
        )
        app.start()
        let favouritesFlow = try #require(app.childCoordinators.last as? FavouritesCoordinator)
        let navigationController = try #require(favouritesFlow.rootViewController as? UINavigationController)
        let favourites = try #require(navigationController.viewControllers.first as? FavouritesViewController)
        favourites.loadViewIfNeeded()

        await waitUntil { favourites.collectionView.numberOfSections == 1 }

        #expect(favourites.collectionView.numberOfItems(inSection: 0) == 2)
    }

    @Test("a favourite that cannot be saved is explained in an alert", .timeLimit(.minutes(1)))
    func explainsFailedSaves() async throws {
        // UIKit presents nothing from a screen that is not in a window, so this test uses a real one.
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let realWindow = UIWindow(windowScene: scene)
        defer { realWindow.isHidden = true }
        let repository = InMemoryFavouritesRepository()
        await repository.fail(with: StorageFailure())
        let app = AppCoordinator(
            window: realWindow,
            dependencies: AppDependencies(
                photoService: PhotoServiceStub(pages: [1: Photo.samples(1...3)]),
                imageLoader: ImageLoaderStub(),
                favouritesRepository: repository
            )
        )
        app.start()
        let tabBarController = try #require(realWindow.rootViewController as? UITabBarController)
        let navigationController = try #require(tabBarController.viewControllers?.first as? UINavigationController)
        let gallery = try #require(navigationController.viewControllers.first as? GalleryViewController)
        gallery.loadViewIfNeeded()
        await waitUntil { gallery.collectionView.numberOfSections == 1 }

        gallery.onSelectPhoto?("1")
        let pager = try #require(navigationController.viewControllers.last as? PhotoPagerViewController)
        pager.loadViewIfNeeded()
        let page = try #require(pager.currentPage)
        page.loadViewIfNeeded()
        page.favouriteButton.sendActions(for: .primaryActionTriggered)
        await waitUntil { tabBarController.presentedViewController is UIAlertController }

        let alert = tabBarController.presentedViewController as? UIAlertController
        #expect(alert?.title == "Couldn't update favourites")
        #expect(!page.favouriteButton.isSelected, "the heart is back to what storage holds")
    }

    @Test("start creates the Gallery and Favourites tabs, in that order")
    func startCreatesBothTabs() throws {
        let tabBarController = try #require(window.rootViewController as? UITabBarController)

        let titles = tabBarController.viewControllers?.map(\.tabBarItem.title)

        #expect(titles == ["Gallery", "Favourites"])
    }

    @Test("start keeps one child coordinator per tab alive")
    func startRetainsChildCoordinators() {
        #expect(sut.childCoordinators.count == 2)
    }

    @Test("each tab starts on its own root screen")
    func tabsShowTheirRootScreens() throws {
        let tabBarController = try #require(window.rootViewController as? UITabBarController)

        let roots = tabBarController.viewControllers?.map { ($0 as? UINavigationController)?.viewControllers.first }

        #expect(roots?.first is GalleryViewController)
        #expect(roots?.last is FavouritesViewController)
    }
}
