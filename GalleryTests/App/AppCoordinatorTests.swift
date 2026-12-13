@testable import Gallery
import Testing
import UIKit

@MainActor
@Suite("AppCoordinator")
struct AppCoordinatorTests {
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

    @Test("start reads the favourites from storage", .timeLimit(.minutes(1)))
    func startLoadsFavourites() async {
        await favouritesRepository.waitForCalls()

        #expect(await favouritesRepository.calls == [.favouriteIDs])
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
