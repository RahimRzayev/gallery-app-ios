import Foundation

/// A named group of favourites, made by the person: "Nature", "People".
///
/// A favourite can be in several collections or in none. A collection holds favourites only:
/// a photo that stops being a favourite leaves every collection.
struct PhotoCollection: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    /// The favourites in it, in no order of their own: they are shown in the order of the favourites.
    var photoIDs: Set<Photo.ID> = []
}
