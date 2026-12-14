import UIKit

/// Where a photo grid should be when the person comes back from the detail screen.
///
/// The detail screen pages through photos while the grid is covered. The grid notes which photo
/// is on show and moves to it when it appears again, not before: while covered its size can be
/// out of date (the device may have been turned), and scrolling it would load pages nobody asked for.
@MainActor
struct PhotoGridReturnPoint {
    /// The photo the person tapped to open the detail screen.
    var openedPhoto: Photo.ID?
    /// The photo the detail screen showed last.
    var shownPhoto: Photo.ID?

    /// Scrolls the grid to the photo shown last, if it cannot be seen. Does it once per visit.
    mutating func bringIntoView(in collectionView: UICollectionView, indexPath: (Photo.ID) -> IndexPath?) {
        guard let photo = shownPhoto else { return }

        shownPhoto = nil
        // A favourite removed meanwhile, or a list replaced by a refresh, no longer holds the photo.
        guard let indexPath = indexPath(photo) else { return }

        // The photo that was tapped stays where it was tapped, even when a bar covers part of it.
        // A photo reached by swiping has to be clear of the bars.
        collectionView.revealItem(at: indexPath, countsAsInViewUnderBars: photo == openedPhoto)
    }
}
