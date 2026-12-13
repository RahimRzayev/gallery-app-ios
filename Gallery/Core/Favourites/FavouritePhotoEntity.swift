import CoreData

/// One favourite as Core Data stores it: a full copy of the photo, so favourites can be shown offline.
///
/// Never leaves `CoreDataFavouritesRepository`. The rest of the app sees `Photo`.
@objc(FavouritePhotoEntity)
final class FavouritePhotoEntity: NSManagedObject {
    @NSManaged var id: String
    @NSManaged var title: String?
    /// `description` is taken by `NSObject`.
    @NSManaged var photoDescription: String?
    @NSManaged var width: Int64
    @NSManaged var height: Int64
    @NSManaged var placeholderColorHex: String?
    @NSManaged var thumbnailURL: URL
    @NSManaged var smallURL: URL
    @NSManaged var regularURL: URL
    @NSManaged var fullURL: URL
    @NSManaged var authorName: String
    @NSManaged var authorUsername: String
    @NSManaged var likes: Int64
    /// When the photo became a favourite.
    @NSManaged var addedAt: Date

    /// The entity's name in `Gallery.xcdatamodeld`.
    private static let entityName = "FavouritePhoto"
    /// The name of the `id` attribute, checked by the compiler.
    static let idKey = #keyPath(FavouritePhotoEntity.id)

    static func request() -> NSFetchRequest<FavouritePhotoEntity> {
        NSFetchRequest(entityName: entityName)
    }

    /// A request for the photo ids alone, each as a dictionary with the key `idKey`. No photo is loaded.
    static func idsRequest() -> NSFetchRequest<NSDictionary> {
        let request = NSFetchRequest<NSDictionary>(entityName: entityName)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = [idKey]
        return request
    }

    /// A request for the favourite with this photo id.
    static func request(id: Photo.ID) -> NSFetchRequest<FavouritePhotoEntity> {
        let request = request()
        request.predicate = NSPredicate(format: "%K == %@", idKey, id)
        return request
    }
}

extension FavouritePhotoEntity {
    func fill(from photo: Photo, addedAt: Date) {
        id = photo.id
        title = photo.title
        photoDescription = photo.description
        width = Int64(photo.size.width)
        height = Int64(photo.size.height)
        placeholderColorHex = photo.placeholderColorHex
        thumbnailURL = photo.imageURLs.thumbnail
        smallURL = photo.imageURLs.small
        regularURL = photo.imageURLs.regular
        fullURL = photo.imageURLs.full
        authorName = photo.author.name
        authorUsername = photo.author.username
        likes = Int64(photo.likes)
        self.addedAt = addedAt
    }

    var photo: Photo {
        Photo(
            id: id,
            title: title,
            description: photoDescription,
            size: Photo.PixelSize(width: Int(width), height: Int(height)),
            placeholderColorHex: placeholderColorHex,
            imageURLs: Photo.ImageURLs(thumbnail: thumbnailURL, small: smallURL, regular: regularURL, full: fullURL),
            author: Photo.Author(name: authorName, username: authorUsername),
            likes: Int(likes)
        )
    }
}
