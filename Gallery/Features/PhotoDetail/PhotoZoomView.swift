import UIKit

/// A picture that can be zoomed inside its own frame, by pinch or by double tap.
///
/// The frame stays where the page put it and works as a window onto the picture: zoomed in,
/// the picture is moved about inside it with one finger.
final class PhotoZoomView: UIScrollView, UIScrollViewDelegate {
    private enum Zoom {
        /// The detail-sized picture is 1080 pixels wide, close to what an iPhone screen shows at
        /// its own size. Much past twice that there is nothing more to see in it, only blur.
        static let maximum: CGFloat = 2.5
        static let onDoubleTap: CGFloat = 2
        /// A pinch let go below this counts as an attempt to get the whole picture back.
        static let snapsBackBelow: CGFloat = 1.1
    }

    let imageView = UIImageView()

    /// Called when the picture goes from fitted to zoomed in, and when it comes back.
    var onZoomedChange: ((Bool) -> Void)?

    var isZoomedIn: Bool { zoomScale > minimumZoomScale }

    /// The size the picture was last fitted to.
    private var fittedSize = CGSize.zero
    private var reportedZoomedIn = false
    /// Without a picture there is only a placeholder colour to zoom into.
    private var hasPicture: Bool { imageView.image != nil }

    override init(frame: CGRect) {
        super.init(frame: frame)

        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = Zoom.maximum
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        // The picture fills this view whatever bars are above it; the page has dealt with them.
        contentInsetAdjustmentBehavior = .never
        // A tap on the status bar scrolls a screen to its top only when one scroll view on it
        // asks for that. It is the page's to answer.
        scrollsToTop = false
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this view is built in code")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Runs on every scroll as well, so only a new size does any work.
        guard bounds.size != fittedSize else { return }

        // A new size (the device was turned, the window was resized) starts again from the whole
        // picture: a zoom made for the old size points somewhere else in the new one.
        fittedSize = bounds.size
        zoomScale = minimumZoomScale
        imageView.frame = CGRect(origin: .zero, size: bounds.size)
        contentSize = bounds.size
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === pinchGestureRecognizer, !hasPicture {
            return false
        }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }

    /// Zooms in on the point, or back out to the whole picture when it is zoomed in already.
    /// Does nothing while there is no picture.
    /// - Parameter point: in the picture's own coordinates.
    func toggleZoom(at point: CGPoint, animated: Bool) {
        guard hasPicture else { return }
        guard !isZoomedIn else {
            setZoomScale(minimumZoomScale, animated: animated)
            return
        }

        let size = CGSize(width: bounds.width / Zoom.onDoubleTap, height: bounds.height / Zoom.onDoubleTap)
        let origin = CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2)
        zoom(to: CGRect(origin: origin, size: size), animated: animated)
    }

    /// Shows the whole picture again, at once.
    func zoomOut() {
        setZoomScale(minimumZoomScale, animated: false)
    }

    @objc private func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        toggleZoom(at: recognizer.location(in: imageView), animated: !UIAccessibility.isReduceMotionEnabled)
    }

    // MARK: - UIScrollViewDelegate

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        guard isZoomedIn != reportedZoomedIn else { return }

        reportedZoomedIn = isZoomedIn
        onZoomedChange?(isZoomedIn)
    }

    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        // Left a hair above its fitted size the picture looks whole, yet still counts as zoomed in:
        // the page would not scroll, for no reason a person could see.
        guard isZoomedIn, scale < Zoom.snapsBackBelow else { return }

        setZoomScale(minimumZoomScale, animated: !UIAccessibility.isReduceMotionEnabled)
    }
}
