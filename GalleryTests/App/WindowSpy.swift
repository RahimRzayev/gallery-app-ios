@testable import Gallery
import UIKit

/// Stands in for the app window: records what the coordinator did with it, without putting anything on screen.
@MainActor
final class WindowSpy: RootWindow {
    var rootViewController: UIViewController?
    private(set) var makeKeyAndVisibleCallCount = 0

    func makeKeyAndVisible() {
        makeKeyAndVisibleCallCount += 1
    }
}
