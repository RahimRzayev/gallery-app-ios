import UIKit

extension UICollectionView {
    /// Scrolls so that the item can be seen. Does nothing when some of it is in view already,
    /// so a grid the person has not moved away from stays exactly where it was.
    ///
    /// - Parameter countsAsInViewUnderBars: whether an item that shows only under the navigation
    ///   bar or the tab bar is taken as in view.
    func revealItem(at indexPath: IndexPath, countsAsInViewUnderBars: Bool = false) {
        layoutIfNeeded()
        guard let frame = layoutAttributesForItem(at: indexPath)?.frame else { return }

        let inView = countsAsInViewUnderBars ? bounds : bounds.inset(by: adjustedContentInset)
        guard !inView.intersects(frame) else { return }

        scrollToItem(at: indexPath, at: .centeredVertically, animated: false)
    }
}
