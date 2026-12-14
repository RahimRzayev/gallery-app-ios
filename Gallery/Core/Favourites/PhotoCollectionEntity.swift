import CoreData

/// One collection as Core Data stores it.
///
/// Never leaves `CoreDataFavouritesRepository`. The rest of the app sees `PhotoCollection`.
@objc(PhotoCollectionEntity)
final class PhotoCollectionEntity: NSManagedObject {
    @NSManaged var id: UUID
    @NSManaged var name: String
    /// Settles the order of the collections on screen.
    @NSManaged var createdAt: Date
    /// Deleting a collection leaves these alone; deleting one of these takes it out of here.
    @NSManaged var photos: Set<FavouritePhotoEntity>

    /// The entity's name in `Gallery.xcdatamodeld`.
    private static let entityName = "PhotoCollection"
    /// The name of the `id` attribute, checked by the compiler.
    private static let idKey = #keyPath(PhotoCollectionEntity.id)

    /// A new, empty collection in `context`. See `FavouritePhotoEntity.insert(into:)` for why
    /// this does not use `init(context:)`.
    static func insert(into context: NSManagedObjectContext) throws -> PhotoCollectionEntity {
        guard let entity = NSEntityDescription.entity(forEntityName: entityName, in: context) else {
            throw PersistentStore.OpeningError.modelNotFound
        }
        return PhotoCollectionEntity(entity: entity, insertInto: context)
    }

    static func request() -> NSFetchRequest<PhotoCollectionEntity> {
        NSFetchRequest(entityName: entityName)
    }

    /// A request for the collection with this id.
    static func request(id: PhotoCollection.ID) -> NSFetchRequest<PhotoCollectionEntity> {
        let request = request()
        request.predicate = NSPredicate(format: "%K == %@", idKey, id as CVarArg)
        return request
    }
}

extension PhotoCollectionEntity {
    var collection: PhotoCollection {
        PhotoCollection(id: id, name: name, photoIDs: Set(photos.map(\.id)))
    }
}
