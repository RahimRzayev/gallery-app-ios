import UIKit

/// What a person can do with collections on the favourites screen: the menu of a photo, the questions
/// asked before a collection is made, renamed or deleted, and the changes themselves.
extension FavouritesViewController {
    // MARK: - Changes

    // The store runs each save, so nothing is kept or cancelled here.

    func createCollection(named name: String, holding photoID: Photo.ID? = nil) {
        Task { [viewModel] in
            await viewModel.createCollection(named: name, holding: photoID)
        }
    }

    func renameCollection(id: PhotoCollection.ID, to name: String) {
        Task { [viewModel] in
            await viewModel.renameCollection(id: id, to: name)
        }
    }

    func deleteCollection(id: PhotoCollection.ID) {
        Task { [viewModel] in
            await viewModel.deleteCollection(id: id)
        }
    }

    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) {
        Task { [viewModel] in
            await viewModel.addPhoto(id: id, toCollection: collectionID)
        }
    }

    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) {
        Task { [viewModel] in
            await viewModel.removePhoto(id: id, fromCollection: collectionID)
        }
    }

    /// Takes the photo out of the collection when it is in there, and puts it in when it is not.
    private func togglePhoto(id: Photo.ID, in collection: PhotoCollection) {
        if collection.photoIDs.contains(id) {
            removePhoto(id: id, fromCollection: collection.id)
        } else {
            addPhoto(id: id, toCollection: collection.id)
        }
    }

    // MARK: - The menu of a photo

    private static var newCollectionActionTitle: String { String(localized: "New Collection…") }

    /// What a long press on a photo offers: its collections, each ticked when the photo is in it,
    /// a new collection for it, and its removal from the favourites.
    func makeMenu(forPhotoWithID id: Photo.ID) -> UIMenu {
        let collections = (collectionsBar?.collections ?? []).map { collection in
            let holdsPhoto = collection.photoIDs.contains(id)
            return UIAction(title: collection.name, state: holdsPhoto ? .on : .off) { [weak self] _ in
                self?.togglePhoto(id: id, in: collection)
            }
        }
        let newCollection = UIAction(
            title: Self.newCollectionActionTitle,
            image: UIImage(systemName: "plus")
        ) { [weak self] _ in
            self?.askForNewCollection(holding: id)
        }
        let remove = UIAction(
            title: Self.removeActionTitle,
            image: UIImage(systemName: "heart.slash"),
            attributes: .destructive
        ) { [weak self] _ in
            self?.removeFavourite(id: id)
        }

        return UIMenu(children: [
            UIMenu(
                title: String(localized: "Collections"),
                image: UIImage(systemName: "rectangle.stack"),
                children: [UIMenu(options: .displayInline, children: collections), newCollection]
            ),
            remove
        ])
    }

    /// The same choices by name, for VoiceOver.
    func accessibilityActions(forPhotoWithID id: Photo.ID) -> [UIAccessibilityCustomAction] {
        let remove = UIAccessibilityCustomAction(name: Self.removeActionTitle) { [weak self] _ in
            self?.removeFavourite(id: id)
            return true
        }
        let collections = (collectionsBar?.collections ?? []).map { collection in
            let holdsPhoto = collection.photoIDs.contains(id)
            let name = holdsPhoto
                ? String(localized: "Remove from “\(collection.name)”")
                : String(localized: "Add to “\(collection.name)”")
            return UIAccessibilityCustomAction(name: name) { [weak self] _ in
                self?.togglePhoto(id: id, in: collection)
                return true
            }
        }
        let newCollection = UIAccessibilityCustomAction(name: Self.newCollectionActionTitle) { [weak self] _ in
            self?.askForNewCollection(holding: id)
            return true
        }
        return [remove] + collections + [newCollection]
    }

    // MARK: - Questions

    /// Asks for the name of a new collection. With `photoID`, that favourite goes into it.
    func askForNewCollection(holding photoID: Photo.ID? = nil) {
        let prompt = UIAlertController.textPrompt(
            title: String(localized: "New Collection"),
            placeholder: String(localized: "Name"),
            confirmTitle: String(localized: "Create")
        ) { [weak self] name in
            self?.createCollection(named: name, holding: photoID)
        }
        present(prompt, animated: true)
    }

    func askForNewName(of collection: PhotoCollection) {
        let prompt = UIAlertController.textPrompt(
            title: String(localized: "Rename Collection"),
            text: collection.name,
            placeholder: String(localized: "Name"),
            confirmTitle: String(localized: "Save")
        ) { [weak self] name in
            self?.renameCollection(id: collection.id, to: name)
        }
        present(prompt, animated: true)
    }

    func confirmDeleting(_ collection: PhotoCollection) {
        let alert = UIAlertController(
            title: String(localized: "Delete “\(collection.name)”?"),
            message: String(localized: "Its photos stay in your favourites."),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "Delete"), style: .destructive) { [weak self] _ in
            self?.deleteCollection(id: collection.id)
        })
        present(alert, animated: true)
    }
}
