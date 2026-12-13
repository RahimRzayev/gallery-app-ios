import Combine
@testable import Gallery

/// A photo list a test can change by hand.
@MainActor
final class PhotoListSourceStub: PhotoListSource {
    @Published var photos: [Photo]

    var photosPublisher: AnyPublisher<[Photo], Never> { $photos.eraseToAnyPublisher() }

    init(photos: [Photo]) {
        self.photos = photos
    }
}
