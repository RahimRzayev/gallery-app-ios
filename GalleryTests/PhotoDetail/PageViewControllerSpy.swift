import UIKit

/// A page controller that records each time it is given pages to show.
///
/// Being given its current page again is what makes a page controller forget which pages it
/// believes are next to it. That is invisible from outside, so the tests count these calls.
final class PageViewControllerSpy: UIPageViewController {
    private(set) var shownPages: [[UIViewController]] = []

    override func setViewControllers(
        _ viewControllers: [UIViewController]?,
        direction: UIPageViewController.NavigationDirection,
        animated: Bool,
        completion: ((Bool) -> Void)? = nil
    ) {
        shownPages.append(viewControllers ?? [])
        super.setViewControllers(viewControllers, direction: direction, animated: animated, completion: completion)
    }
}
