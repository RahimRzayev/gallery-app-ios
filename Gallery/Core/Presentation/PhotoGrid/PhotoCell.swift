import UIKit

/// One square thumbnail of the grid.
final class PhotoCell: UICollectionViewCell {
    private enum Badge {
        static let size: CGFloat = 22
        static let inset: CGFloat = 6
        static let symbolPointSize: CGFloat = 11
    }

    /// Whether the heart that marks a favourite is showing.
    var showsFavouriteBadge: Bool { !favouriteBadge.isHidden }

    private let imageView = UIImageView()
    private let favouriteBadge = UIImageView()
    private var loadTask: Task<Void, Never>?
    /// The image this cell shows or is loading. A cell is reused for many photos, so a finished
    /// load checks this before showing its image.
    private var representedURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.accessibilityIgnoresInvertColors = true
        imageView.frame = contentView.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(imageView)
        setUpFavouriteBadge()

        isAccessibilityElement = true
        accessibilityTraits = .image
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this cell is built in code")
    }

    /// The heart sits on a small disc of the background colour, so it reads on a photo of any colour.
    private func setUpFavouriteBadge() {
        favouriteBadge.image = UIImage(
            systemName: "heart.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: Badge.symbolPointSize, weight: .semibold)
        )
        favouriteBadge.tintColor = .systemPink
        favouriteBadge.contentMode = .center
        favouriteBadge.backgroundColor = .systemBackground
        favouriteBadge.layer.cornerRadius = Badge.size / 2
        favouriteBadge.isHidden = true
        favouriteBadge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(favouriteBadge)

        NSLayoutConstraint.activate([
            favouriteBadge.widthAnchor.constraint(equalToConstant: Badge.size),
            favouriteBadge.heightAnchor.constraint(equalToConstant: Badge.size),
            favouriteBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -Badge.inset),
            favouriteBadge.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -Badge.inset)
        ])
    }

    func configure(with photo: Photo, isFavourite: Bool, imageLoader: any ImageLoader) {
        accessibilityLabel = Self.accessibilityLabel(for: photo)
        // Set before anything can return early: a cell is told about the same photo again when only its heart changed.
        favouriteBadge.isHidden = !isFavourite
        accessibilityValue = isFavourite ? String(localized: "Favourite") : nil
        // The photo's dominant colour fills the square until the image arrives.
        let placeholderColor = photo.placeholderColorHex.flatMap(UIColor.init(hexString:))
        contentView.backgroundColor = placeholderColor ?? .secondarySystemFill

        // `small` is about 400 pixels wide, which fills a cell on every current screen; `thumbnail` (200) does not.
        let url = photo.imageURLs.small
        guard url != representedURL else { return }

        loadTask?.cancel()
        representedURL = url

        if let cachedImage = imageLoader.cachedImage(for: url) {
            imageView.image = cachedImage
            imageView.alpha = 1
            return
        }

        imageView.image = nil
        loadTask = Task { [weak self] in
            guard let image = try? await imageLoader.image(for: url) else { return }
            self?.show(image, loadedFrom: url)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()

        // Stops a download nobody will see, and keeps the previous photo from flashing in the next one's place.
        loadTask?.cancel()
        loadTask = nil
        representedURL = nil
        imageView.image = nil
    }

    private func show(_ image: UIImage, loadedFrom url: URL) {
        guard url == representedURL else { return }

        imageView.image = image
        imageView.alpha = 0
        UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            self.imageView.alpha = 1
        }
    }

    private static func accessibilityLabel(for photo: Photo) -> String {
        let title = photo.title ?? String(localized: "Photo")
        return String(localized: "\(title), by \(photo.author.name)")
    }
}
