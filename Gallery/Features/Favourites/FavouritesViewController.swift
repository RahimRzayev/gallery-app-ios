import UIKit

/// Placeholder for the favourites list. The list arrives with the favourites feature.
final class FavouritesViewController: UIViewController {
    init() {
        super.init(nibName: nil, bundle: nil)
        title = String(localized: "Favourites")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this screen is built in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground

        var configuration = UIContentUnavailableConfiguration.empty()
        configuration.image = UIImage(systemName: "heart")
        configuration.text = String(localized: "No favourites yet")
        configuration.secondaryText = String(localized: "Tap the heart on a photo to keep it here.")
        contentUnavailableConfiguration = configuration
    }
}
