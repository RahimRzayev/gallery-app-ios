import Combine
import UIKit

/// One page of the detail screen: a photo, what is known about it, and its heart.
final class PhotoDetailViewController: UIViewController {
    private enum Layout {
        /// Height kept free under the picture, so the texts start on the first screen and it is
        /// plain that the page goes on. At the usual text sizes the title and the heart fit in it.
        static let roomForTexts: CGFloat = 76
        static let imageToTexts: CGFloat = 16
        static let titleToSubtitle: CGFloat = 2
        static let headerToDescription: CGFloat = 12
        static let bottom: CGFloat = 24
    }

    /// The photo this page shows. The pager uses it to find the pages next to this one.
    var photo: Photo { viewModel.photo }

    /// The picture, in a frame it can be zoomed in.
    let zoomView = PhotoZoomView()
    var imageView: UIImageView { zoomView.imageView }
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let descriptionLabel = UILabel()
    let favouriteButton = FavouriteButton()
    /// Shown in place of the picture when none could be loaded.
    let imageFailureView = UIStackView()
    /// Scrolls the page when the picture and the texts are taller than the screen.
    let scrollView = UIScrollView()

    private let viewModel: any PhotoDetailViewModeling
    private let imageLoader: any ImageLoader

    private let contentView = UIView()
    private let retryButton = UIButton(configuration: .bordered())
    private var subscriptions: Set<AnyCancellable> = []
    private var imageLoad: Task<Void, Never>?
    private var showsFullImage = false

    init(viewModel: any PhotoDetailViewModeling, imageLoader: any ImageLoader) {
        self.viewModel = viewModel
        self.imageLoader = imageLoader
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this screen is built in code")
    }

    deinit {
        // The pager drops a page once it is two swipes away. Its picture is no longer wanted then.
        imageLoad?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        setUpViews()
        layOutViews()
        show(viewModel.content)
        bindViewModel()
        // Started here, not when the page appears: the pager builds the next page ahead of the swipe,
        // so its picture is usually there by the time it slides in.
        loadImage()
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)

        // A picture that could not be loaded gets another try each time its page comes back.
        loadImage()
    }

    /// Undoes any zoom, at once. For a page that has just been swiped away.
    func showWholePicture() {
        zoomView.zoomOut()
    }

    // MARK: - Setup

    private func setUpViews() {
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.accessibilityIgnoresInvertColors = true
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image

        titleLabel.font = Self.titleFont
        titleLabel.accessibilityTraits = .header
        subtitleLabel.font = .preferredFont(forTextStyle: .subheadline)
        subtitleLabel.textColor = .secondaryLabel
        descriptionLabel.font = .preferredFont(forTextStyle: .body)
        for label in [titleLabel, subtitleLabel, descriptionLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }

        favouriteButton.addAction(UIAction { [weak self] _ in self?.toggleFavourite() }, for: .primaryActionTriggered)

        // Zoomed in, a finger moves the picture inside its frame. The page under it keeps still.
        zoomView.onZoomedChange = { [weak self] isZoomedIn in self?.scrollView.isScrollEnabled = !isZoomedIn }

        let failureLabel = UILabel()
        failureLabel.text = String(localized: "Couldn't load this photo")
        failureLabel.font = .preferredFont(forTextStyle: .footnote)
        failureLabel.adjustsFontForContentSizeCategory = true
        failureLabel.textColor = .secondaryLabel
        failureLabel.textAlignment = .center
        failureLabel.numberOfLines = 0
        retryButton.configuration?.title = String(localized: "Try Again")
        retryButton.addAction(UIAction { [weak self] _ in self?.loadImage() }, for: .primaryActionTriggered)
        imageFailureView.axis = .vertical
        imageFailureView.alignment = .center
        imageFailureView.spacing = 12
        imageFailureView.isHidden = true
        imageFailureView.addArrangedSubview(failureLabel)
        imageFailureView.addArrangedSubview(retryButton)
    }

    private func layOutViews() {
        let titles = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        titles.axis = .vertical
        titles.spacing = Layout.titleToSubtitle
        let header = makeHeader(titles: titles)
        let texts = UIStackView(arrangedSubviews: [header, descriptionLabel])
        texts.axis = .vertical
        texts.alignment = .leading
        texts.spacing = Layout.headerToDescription

        // Every page starts below the navigation bar. Left to itself, the scroll view would do that
        // only for pages long enough to scroll, and short pages would sit higher than long ones.
        scrollView.contentInsetAdjustmentBehavior = .always
        scrollView.alwaysBounceVertical = true
        scrollView.frame = view.bounds
        scrollView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        for subview in [zoomView, imageFailureView, texts] {
            contentView.addSubview(subview)
        }
        for constrained in [contentView, zoomView, imageFailureView, texts] {
            constrained.translatesAutoresizingMaskIntoConstraints = false
        }

        let readable = view.readableContentGuide

        NSLayoutConstraint.activate(pictureConstraints() + [
            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            // As wide as the part of the page clear of the safe area. Held sideways, an iPhone cuts the
            // safe area in at both ends; content as wide as the whole frame would then have room to slide
            // left and right under the finger.
            contentView.widthAnchor.constraint(equalTo: scrollView.safeAreaLayoutGuide.widthAnchor),

            // The texts end at the readable margin. Their container runs on to the edge of the page:
            // the heart's touch target reaches past that margin, and a view takes no taps outside its parent.
            texts.topAnchor.constraint(equalTo: zoomView.bottomAnchor, constant: Layout.imageToTexts),
            texts.leadingAnchor.constraint(equalTo: readable.leadingAnchor),
            texts.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            texts.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -Layout.bottom),
            favouriteButton.heartTrailingAnchor.constraint(equalTo: readable.trailingAnchor),
            descriptionLabel.trailingAnchor.constraint(equalTo: readable.trailingAnchor)
        ])
    }

    /// The picture is as wide as the page unless that would push the texts off the screen.
    /// Then it keeps its proportions and sits in the middle, narrower.
    private func pictureConstraints() -> [NSLayoutConstraint] {
        let fillsWidth = zoomView.widthAnchor.constraint(equalTo: contentView.widthAnchor)
        fillsWidth.priority = .defaultHigh

        return [
            zoomView.topAnchor.constraint(equalTo: contentView.topAnchor),
            zoomView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            zoomView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor),
            fillsWidth,
            zoomView.widthAnchor.constraint(
                equalTo: zoomView.heightAnchor,
                multiplier: viewModel.content.aspectRatio
            ),
            zoomView.heightAnchor.constraint(
                lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor,
                constant: -Layout.roomForTexts
            ),

            imageFailureView.centerXAnchor.constraint(equalTo: zoomView.centerXAnchor),
            imageFailureView.centerYAnchor.constraint(equalTo: zoomView.centerYAnchor),
            imageFailureView.leadingAnchor.constraint(greaterThanOrEqualTo: zoomView.leadingAnchor, constant: 16),
            retryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ]
    }

    /// The title and the author on the leading side, the heart on the trailing side, centred on them.
    private func makeHeader(titles: UIStackView) -> UIView {
        let header = UIView()
        header.addSubview(titles)
        header.addSubview(favouriteButton)
        titles.translatesAutoresizingMaskIntoConstraints = false
        favouriteButton.translatesAutoresizingMaskIntoConstraints = false

        // The header is as tall as the taller of the two and both sit on its middle line.
        let hugsTitles = header.heightAnchor.constraint(equalTo: titles.heightAnchor)
        hugsTitles.priority = .defaultLow

        NSLayoutConstraint.activate([
            titles.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            titles.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            titles.topAnchor.constraint(greaterThanOrEqualTo: header.topAnchor),
            titles.trailingAnchor.constraint(equalTo: favouriteButton.leadingAnchor),

            favouriteButton.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            favouriteButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            favouriteButton.topAnchor.constraint(greaterThanOrEqualTo: header.topAnchor),
            hugsTitles
        ])
        return header
    }

    private func bindViewModel() {
        viewModel.isFavouritePublisher
            .sink { [weak self] isFavourite in
                guard let self else { return }

                // The state this page opens with is shown as it is. Only a change made while it is on screen animates.
                favouriteButton.setFavourite(isFavourite, animated: view.window != nil)
            }
            .store(in: &subscriptions)
    }

    // MARK: - Rendering

    private func show(_ content: PhotoDetailContent) {
        titleLabel.text = content.title
        titleLabel.isHidden = content.title == nil
        subtitleLabel.text = content.subtitle
        descriptionLabel.text = content.description
        descriptionLabel.isHidden = content.description == nil

        // The caption is the title right below, so VoiceOver would read it twice if the picture carried it too.
        imageView.accessibilityLabel = String(localized: "Photo")
        // The photo's dominant colour fills its place until the picture arrives, as in the grid.
        let placeholderColor = content.placeholderColorHex.flatMap(UIColor.init(hexString:))
        imageView.backgroundColor = placeholderColor ?? .secondarySystemFill
    }

    /// Shows the best picture there is now, then loads the detail-sized one.
    private func loadImage() {
        guard !showsFullImage, imageLoad == nil else { return }

        let content = viewModel.content
        if let fullImage = imageLoader.cachedImage(for: content.imageURL) {
            show(fullImage, isFullImage: true, animated: false)
            return
        }
        // The grid has just shown this photo in a smaller size, so that picture is usually in memory.
        if imageView.image == nil, let preview = imageLoader.cachedImage(for: content.previewURL) {
            show(preview, isFullImage: false, animated: false)
        }

        imageFailureView.isHidden = true
        imageLoad = Task { [weak self, imageLoader] in
            var image = try? await imageLoader.image(for: content.imageURL)
            let isFullImage = image != nil
            if image == nil, self?.showsNoPicture == true {
                // Without a connection the smaller picture may still be on disk. It beats an empty page.
                image = try? await imageLoader.image(for: content.previewURL)
            }
            guard !Task.isCancelled, let self else { return }

            imageLoad = nil
            if let image {
                show(image, isFullImage: isFullImage, animated: true)
            } else if imageView.image == nil {
                showImageFailure()
            }
        }
    }

    private var showsNoPicture: Bool { imageView.image == nil }

    private func show(_ image: UIImage, isFullImage: Bool, animated: Bool) {
        showsFullImage = isFullImage
        imageFailureView.isHidden = true
        guard animated else {
            imageView.image = image
            return
        }

        UIView.transition(
            with: imageView,
            duration: 0.2,
            options: [.transitionCrossDissolve, .allowUserInteraction]
        ) {
            self.imageView.image = image
        }
    }

    private func showImageFailure() {
        // A neutral surface: the message has to be readable, and the photo's own colour can be anything.
        imageView.backgroundColor = .secondarySystemBackground
        imageFailureView.isHidden = false
    }

    // MARK: - User actions

    private func toggleFavourite() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        // Neither kept nor cancelled: a heart tapped just before leaving the screen still counts.
        // The favourites store runs the save itself, in the order the taps came.
        Task { [viewModel] in
            await viewModel.toggleFavourite()
        }
    }

    private static var titleFont: UIFont {
        let descriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title3)
        // Size 0 keeps the size of the text style, so the title still follows the reader's text size.
        return UIFont(descriptor: descriptor.withSymbolicTraits(.traitBold) ?? descriptor, size: 0)
    }
}
