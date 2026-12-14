import UIKit

/// Builds the detail screen: a pager over a list of photos, one page per photo.
///
/// In one place because both tabs open it, each over its own list.
@MainActor
enum PhotoDetailScreen {
    /// - Parameters:
    ///   - id: The photo the screen opens on.
    ///   - list: The photos that can be swiped through.
    ///   - onDisplayPhoto: Called with the position in `list` of each photo that comes on screen.
    static func make(
        showing id: Photo.ID,
        in list: any PhotoListSource,
        imageLoader: any ImageLoader,
        favouritesStore: any FavouritesStoring,
        onDisplayPhoto: ((Int) -> Void)? = nil
    ) -> PhotoPagerViewController {
        let viewModel = PhotoPagerViewModel(source: list, startID: id)
        viewModel.onDisplayPhoto = onDisplayPhoto

        return PhotoPagerViewController(viewModel: viewModel) { photo in
            PhotoDetailViewController(
                viewModel: PhotoDetailViewModel(photo: photo, favouritesStore: favouritesStore),
                imageLoader: imageLoader
            )
        }
    }
}
