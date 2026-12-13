import UIKit

/// The end of the photo list: a spinner while the next page loads, or what went wrong with a way to retry.
final class GalleryFooterView: UICollectionReusableView {
    var onRetry: (() -> Void)?

    private let spinner = UIActivityIndicatorView(style: .medium)
    private let messageLabel = UILabel()
    private let retryButton = UIButton(configuration: .bordered())

    override init(frame: CGRect) {
        super.init(frame: frame)

        messageLabel.font = .preferredFont(forTextStyle: .footnote)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        retryButton.configuration?.title = String(localized: "Try Again")
        retryButton.addAction(UIAction { [weak self] _ in self?.onRetry?() }, for: .primaryActionTriggered)

        let stack = UIStackView(arrangedSubviews: [spinner, messageLabel, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        // The height never drops below one comfortable row, so the list does not jump as the footer changes.
        let minimumHeight = heightAnchor.constraint(greaterThanOrEqualToConstant: 64)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            minimumHeight,
            // The smallest touch target the platform guidelines allow.
            retryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this view is built in code")
    }

    func show(_ state: GalleryViewState.NextPage) {
        var message: String?
        var isLoading = false
        var canRetry = false

        switch state {
        case .idle:
            break
        case .loading:
            isLoading = true
        case .failed(let failure):
            message = failure.title
            canRetry = true
        case .finished:
            message = String(localized: "No more photos")
        }

        messageLabel.text = message
        messageLabel.isHidden = message == nil
        retryButton.isHidden = !canRetry
        spinner.isHidden = !isLoading
        if isLoading {
            spinner.startAnimating()
        } else {
            spinner.stopAnimating()
        }

        // The grid measured this view for its previous content. This asks it to measure again.
        invalidateIntrinsicContentSize()
    }
}
