import Combine

/// A photo list that never changes: the photos as they were at one moment.
///
/// The detail screen opened from the favourites pages through one of these. A photo that stops being
/// a favourite while it is open keeps its page, with an empty heart: a slip of the finger can be
/// taken back, and nobody is thrown to another photo by their own tap.
@MainActor
final class PhotoListSnapshot: PhotoListSource {
    let photos: [Photo]

    var photosPublisher: AnyPublisher<[Photo], Never> { Just(photos).eraseToAnyPublisher() }

    init(photos: [Photo]) {
        self.photos = photos
    }
}
