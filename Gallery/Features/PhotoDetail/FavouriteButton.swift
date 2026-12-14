import UIKit

/// The heart on a photo: filled when the photo is a favourite. Tapping it asks for that to change.
///
/// The button never changes its own state. The screen sets it with `setFavourite(_:animated:)`
/// when the favourites change, so the heart always shows what is true.
final class FavouriteButton: UIButton {
    private enum Motion {
        /// How far the heart shrinks under the finger: about 4 points, enough to be seen next to it.
        static let pressedScale: CGFloat = 0.85
        static let pressDuration: TimeInterval = 0.12
        static let releaseDuration: TimeInterval = 0.25
        static let fillDuration: TimeInterval = 0.15
        /// The one moment that is allowed to overshoot: the heart filling in.
        static let popDuration: TimeInterval = 0.35
        static let popBounce: CGFloat = 0.5
    }

    /// The trailing edge of the heart itself. The touch target is wider than the heart, so a screen
    /// that wants the heart on its margin lines up this edge, not the button's.
    var heartTrailingAnchor: NSLayoutXAxisAnchor { heartView.trailingAnchor }

    private static let minimumTarget: CGFloat = 44

    private let heartView = UIImageView()

    /// The size comes from the constraints above alone. A plain button reports a size of its own
    /// that has nothing to do with the heart.
    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)

        // The heart follows the text size, like the title next to it.
        heartView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .title2)
        heartView.image = Self.heart(isFilled: false)
        heartView.tintColor = .systemPink
        heartView.translatesAutoresizingMaskIntoConstraints = false
        // The heart is exactly as large as its symbol, so its edges can be lined up with other things.
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            heartView.setContentHuggingPriority(.required, for: axis)
            heartView.setContentCompressionResistancePriority(.required, for: axis)
        }
        addSubview(heartView)

        // The button is the smallest touch target the platform guidelines allow, and grows only when
        // a large text size makes the heart larger than that.
        let prefersMinimumWidth = widthAnchor.constraint(equalToConstant: Self.minimumTarget)
        let prefersMinimumHeight = heightAnchor.constraint(equalToConstant: Self.minimumTarget)
        prefersMinimumWidth.priority = .defaultHigh
        prefersMinimumHeight.priority = .defaultHigh

        NSLayoutConstraint.activate([
            heartView.centerXAnchor.constraint(equalTo: centerXAnchor),
            heartView.centerYAnchor.constraint(equalTo: centerYAnchor),
            widthAnchor.constraint(greaterThanOrEqualToConstant: Self.minimumTarget),
            heightAnchor.constraint(greaterThanOrEqualToConstant: Self.minimumTarget),
            widthAnchor.constraint(greaterThanOrEqualTo: heartView.widthAnchor),
            heightAnchor.constraint(greaterThanOrEqualTo: heartView.heightAnchor),
            prefersMinimumWidth,
            prefersMinimumHeight
        ])

        accessibilityLabel = String(localized: "Favourite")
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this button is built in code")
    }

    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }

            if isHighlighted {
                showPressed()
            } else {
                showReleased()
            }
        }
    }

    /// Shows the heart filled or empty.
    ///
    /// - Parameter animated: Pass `false` for the state a screen opens with, so the heart does not
    ///   celebrate a favourite that was made earlier.
    func setFavourite(_ isFavourite: Bool, animated: Bool) {
        guard isFavourite != isSelected else { return }

        isSelected = isFavourite
        // A button does not pass its selected state on to VoiceOver by itself. With this it reads
        // "Selected, Favourite, button" for a favourite.
        accessibilityTraits = isFavourite ? [.button, .selected] : .button
        let heart = Self.heart(isFilled: isFavourite)
        guard animated else {
            heartView.image = heart
            return
        }

        UIView.transition(
            with: heartView,
            duration: Motion.fillDuration,
            options: [.transitionCrossDissolve, .beginFromCurrentState, .allowUserInteraction]
        ) {
            self.heartView.image = heart
        }

        // Only becoming a favourite is marked with a pop. Leaving the favourites stays quiet.
        guard isFavourite, !UIAccessibility.isReduceMotionEnabled else { return }

        heartView.transform = CGAffineTransform(scaleX: Motion.pressedScale, y: Motion.pressedScale)
        UIView.animate(
            springDuration: Motion.popDuration,
            bounce: Motion.popBounce,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.heartView.transform = .identity
        }
    }

    // MARK: - Press feedback

    private func showPressed() {
        UIView.animate(
            withDuration: Motion.pressDuration,
            delay: 0,
            options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]
        ) {
            // Without motion, the press still has to answer the finger: the heart dims instead of shrinking.
            if UIAccessibility.isReduceMotionEnabled {
                self.heartView.alpha = 0.5
            } else {
                self.heartView.transform = CGAffineTransform(scaleX: Motion.pressedScale, y: Motion.pressedScale)
            }
        }
    }

    private func showReleased() {
        UIView.animate(
            springDuration: Motion.releaseDuration,
            bounce: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.heartView.alpha = 1
            self.heartView.transform = .identity
        }
    }

    private static func heart(isFilled: Bool) -> UIImage? {
        UIImage(systemName: isFilled ? "heart.fill" : "heart")
    }
}
