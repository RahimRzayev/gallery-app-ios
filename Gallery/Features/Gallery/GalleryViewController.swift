import UIKit

/// Placeholder for the photo grid. The grid arrives with the gallery feature.
final class GalleryViewController: UIViewController {
    init() {
        super.init(nibName: nil, bundle: nil)
        title = String(localized: "Gallery")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this screen is built in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground

        var configuration = UIContentUnavailableConfiguration.empty()
        configuration.image = UIImage(systemName: "photo.on.rectangle.angled")
        configuration.text = String(localized: "No photos yet")
        configuration.secondaryText = String(localized: "Photos from Unsplash will appear here.")
        contentUnavailableConfiguration = configuration
    }
}
