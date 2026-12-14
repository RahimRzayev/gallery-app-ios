@testable import Gallery

/// Favourites kept in memory, for tests of code that uses a repository.
///
/// It records every call, can be told to fail, and can hold calls so a test can act while one is in flight.
actor InMemoryFavouritesRepository: FavouritesRepository {
    enum Call: Equatable {
        case allFavourites
        case add(Photo.ID)
        case remove(Photo.ID)
    }

    private(set) var calls: [Call] = []

    /// The calls that change what is stored, in the order they arrived.
    var changes: [Call] {
        calls.filter { $0 != .allFavourites }
    }

    private var photos: [Photo]
    private var error: (any Error)?
    private var isHolding = false

    /// - Parameter photos: The favourites to start with, newest first.
    init(photos: [Photo] = []) {
        self.photos = photos
    }

    /// Makes every later call fail with `error`, or succeed again when it is `nil`.
    func fail(with error: (any Error)?) {
        self.error = error
    }

    /// Makes every call wait, from the next one on, until `release()`.
    func hold() {
        isHolding = true
    }

    func release() {
        isHolding = false
    }

    /// Returns once at least `count` calls have arrived.
    func waitForCalls(_ count: Int = 1) async {
        while calls.count < count, !Task.isCancelled {
            await Task.yield()
        }
    }

    func allFavourites() async throws -> [Photo] {
        try await begin(.allFavourites)
        return photos
    }

    func add(_ photo: Photo) async throws {
        try await begin(.add(photo.id))
        guard !photos.contains(where: { $0.id == photo.id }) else { return }

        photos.insert(photo, at: 0)
    }

    func remove(id: Photo.ID) async throws {
        try await begin(.remove(id))
        photos.removeAll { $0.id == id }
    }

    private func begin(_ call: Call) async throws {
        calls.append(call)
        while isHolding, !Task.isCancelled {
            await Task.yield()
        }
        if let error {
            throw error
        }
    }
}

extension FavouritesStore {
    /// A store over empty storage, for tests in which favourites play no part.
    static func withoutFavourites() -> FavouritesStore {
        FavouritesStore(repository: InMemoryFavouritesRepository())
    }
}
