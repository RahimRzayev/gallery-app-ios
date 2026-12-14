import Combine
import UIKit

/// The detail screen: one photo per page, swiped through sideways.
final class PhotoPagerViewController: UIViewController {
    /// The page on screen, or the one being swiped away from.
    var currentPage: PhotoDetailViewController? {
        pageViewController.viewControllers?.first as? PhotoDetailViewController
    }

    private let viewModel: any PhotoPagerViewModeling
    private let makePage: (Photo) -> PhotoDetailViewController

    private let pageViewController: UIPageViewController
    private var subscriptions: Set<AnyCancellable> = []
    /// True from the start of a swipe until a swipe has come to rest.
    ///
    /// A flag and not a count: if the page controller ever leaves out one "finished" call, a count
    /// stays wrong for good, and a flag is put right by the next swipe. The price is that a swipe begun
    /// before the last one ended is no longer covered once that last one reports its end.
    private var isSwiping = false
    private var neighboursAreOutdated = false

    /// - Parameters:
    ///   - pageViewController: The system pager this screen drives. Tests hand in one that records its calls.
    ///   - makePage: Builds the page of one photo. The coordinator decides what a page is made of.
    init(
        viewModel: any PhotoPagerViewModeling,
        pageViewController: UIPageViewController = PhotoPagerViewController.makePageViewController(),
        makePage: @escaping (Photo) -> PhotoDetailViewController
    ) {
        self.viewModel = viewModel
        self.pageViewController = pageViewController
        self.makePage = makePage
        super.init(nibName: nil, bundle: nil)

        navigationItem.largeTitleDisplayMode = .never
        // A photo gets the whole screen. The tabs come back with the grid.
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this screen is built in code")
    }

    static func makePageViewController() -> UIPageViewController {
        UIPageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: 16]
        )
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground

        addChild(pageViewController)
        pageViewController.view.frame = view.bounds
        pageViewController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(pageViewController.view)
        pageViewController.didMove(toParent: self)
        pageViewController.dataSource = self
        pageViewController.delegate = self

        if let photo = viewModel.currentPhoto {
            pageViewController.setViewControllers([makePage(photo)], direction: .forward, animated: false)
            viewModel.didShow(photo)
        }
        followScrolling(of: currentPage)

        viewModel.neighboursChanged
            .sink { [weak self] in self?.refreshNeighbours() }
            .store(in: &subscriptions)
    }

    /// Tells the navigation bar which scroll view it sits above. The bar finds one by itself only in
    /// the screen it shows, and here the scroll view belongs to a page inside that screen.
    private func followScrolling(of page: PhotoDetailViewController?) {
        setContentScrollView(page?.scrollView)
    }

    /// Makes the page controller ask again which photos are next to the current one.
    ///
    /// It remembers the answers it got, including "nothing after this one" at the end of the list.
    /// Without this, photos that arrive later could never be swiped to.
    private func refreshNeighbours() {
        guard !isSwiping else {
            // Replacing the pages under a moving finger would cut the swipe short.
            neighboursAreOutdated = true
            return
        }
        guard let currentPage else { return }

        neighboursAreOutdated = false
        pageViewController.setViewControllers([currentPage], direction: .forward, animated: false)
    }
}

extension PhotoPagerViewController: UIPageViewControllerDataSource {
    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        guard let page = viewController as? PhotoDetailViewController else { return nil }

        return viewModel.photo(before: page.photo).map(makePage)
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        guard let page = viewController as? PhotoDetailViewController else { return nil }

        return viewModel.photo(after: page.photo).map(makePage)
    }
}

extension PhotoPagerViewController: UIPageViewControllerDelegate {
    func pageViewController(
        _ pageViewController: UIPageViewController,
        willTransitionTo pendingViewControllers: [UIViewController]
    ) {
        isSwiping = true
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        isSwiping = false

        if completed, let currentPage {
            viewModel.didShow(currentPage.photo)
            followScrolling(of: currentPage)
            // The page left behind stays next door. Swiped back to, it shows the whole picture.
            for case let page as PhotoDetailViewController in previousViewControllers {
                page.showWholePicture()
            }
        }
        if neighboursAreOutdated {
            refreshNeighbours()
        }
    }
}
