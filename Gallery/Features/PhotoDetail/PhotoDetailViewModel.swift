import Combine
import Foundation

/// Everything about one photo that the detail page shows and that never changes.
struct PhotoDetailContent: Equatable {
    /// The photo's caption. `nil` when it has none: the title is then left out.
    let title: String?
    /// Who took the photo.
    let subtitle: String
    /// The photographer's own text. `nil` when there is none.
    let description: String?
    /// The picture in the size the detail page shows.
    let imageURL: URL
    /// The picture in the size the grid showed. Usually in memory already, so it can be shown at once.
    let previewURL: URL
    let placeholderColorHex: String?
    /// Width divided by height.
    let aspectRatio: Double
}

/// What one page of the detail screen needs.
@MainActor
protocol PhotoDetailViewModeling: AnyObject {
    /// The photo this page is about.
    var photo: Photo { get }

    var content: PhotoDetailContent { get }

    /// Whether the photo is a favourite: the current answer at once, then every change.
    var isFavouritePublisher: AnyPublisher<Bool, Never> { get }

    /// Makes the photo a favourite, or stops it being one.
    func toggleFavourite() async
}

/// Describes one photo for the detail page and connects its heart to the favourites.
@MainActor
final class PhotoDetailViewModel: PhotoDetailViewModeling {
    let photo: Photo
    let content: PhotoDetailContent

    var isFavouritePublisher: AnyPublisher<Bool, Never> {
        favouritesStore.favouriteIDsPublisher
            .map { [id = photo.id] in $0.contains(id) }
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    private let favouritesStore: any FavouritesStoring

    init(photo: Photo, favouritesStore: any FavouritesStoring) {
        self.photo = photo
        self.favouritesStore = favouritesStore
        content = PhotoDetailContent(
            title: Self.shownText(photo.title).map(Self.capitalisingFirstLetter),
            subtitle: String(localized: "by \(photo.author.name)"),
            description: Self.shownText(photo.description),
            imageURL: photo.imageURLs.regular,
            previewURL: photo.imageURLs.small,
            placeholderColorHex: photo.placeholderColorHex,
            aspectRatio: photo.size.height > 0 ? Double(photo.size.width) / Double(photo.size.height) : 1
        )
    }

    func toggleFavourite() async {
        await favouritesStore.toggle(photo)
    }

    /// The text without the space around it, or `nil` when nothing is left.
    private static func shownText(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Unsplash captions are written as sentences without a capital, such as "a lighthouse at dusk".
    private static func capitalisingFirstLetter(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}
