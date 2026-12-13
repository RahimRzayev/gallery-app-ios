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

    private let pageViewController = UIPageViewController(
        transitionStyle: .scroll,
        navigationOrientation: .horizontal,
        options: [.interPageSpacing: 16]
    )
    private var subscriptions: Set<AnyCancellable> = []
    /// Swipes that have started and not come to rest yet.
    private var runningSwipes = 0
    private var neighboursAreOutdated = false

    /// - Parameter makePage: Builds the page of one photo. The coordinator decides what a page is made of.
    init(viewModel: any PhotoPagerViewModeling, makePage: @escaping (Photo) -> PhotoDetailViewController) {
        self.viewModel = viewModel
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

        viewModel.neighboursChanged
            .sink { [weak self] in self?.refreshNeighbours() }
            .store(in: &subscriptions)
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)

        letPagingGoBeforeBackSwipe()
    }

    /// Since iOS 26 a swipe to the right anywhere on a screen goes back. On this screen that swipe
    /// means "previous photo", so paging gets the first say. The swipe from the screen's edge still goes back.
    private func letPagingGoBeforeBackSwipe() {
        guard #available(iOS 26, *),
              let backSwipe = navigationController?.interactiveContentPopGestureRecognizer,
              let pagingScrollView = pageViewController.view.subviews.lazy.compactMap({ $0 as? UIScrollView }).first
        else { return }

        backSwipe.require(toFail: pagingScrollView.panGestureRecognizer)
    }

    /// Makes the page controller ask again which photos are next to the current one.
    ///
    /// It remembers the answers it got, including "nothing after this one" at the end of the list.
    /// Without this, photos that arrive later could never be swiped to.
    private func refreshNeighbours() {
        guard runningSwipes == 0 else {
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
        runningSwipes += 1
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        runningSwipes = max(0, runningSwipes - 1)

        if completed, let currentPage {
            viewModel.didShow(currentPage.photo)
        }
        if neighboursAreOutdated {
            refreshNeighbours()
        }
    }
}
