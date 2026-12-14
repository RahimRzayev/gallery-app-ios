@testable import Gallery
import Testing
import UIKit

/// The search field of the feed, and what a grid of search results does differently from the feed.
@MainActor
@Suite("GalleryViewController search")
struct GalleryViewControllerSearchTests {
    private func makeSUT(
        _ service: PhotoServiceStub,
        kind: GalleryViewController.Kind = .feed
    ) -> GalleryViewController {
        let sut = GalleryViewController(
            viewModel: GalleryViewModel(photoService: service, favourites: FavouritesStore.withoutFavourites()),
            imageLoader: ImageLoaderStub(),
            kind: kind
        )
        sut.loadViewIfNeeded()
        return sut
    }

    @Test("the feed has a search field; a results screen has none and is named after the words")
    func offersSearchOnTheFeedOnly() {
        let feed = makeSUT(PhotoServiceStub())
        let results = makeSUT(PhotoServiceStub(), kind: .searchResults(query: "forest"))

        #expect(feed.title == "Gallery")
        #expect(feed.navigationItem.searchController?.searchBar.placeholder == "Search photos")
        #expect(feed.navigationItem.hidesSearchBarWhenScrolling == false, "in sight without a pull down")
        #expect(results.title == "forest")
        #expect(results.navigationItem.searchController == nil)
        #expect(results.navigationItem.largeTitleDisplayMode == .never)
    }

    @Test("\"Search\" reports the words without the space around them; nothing but space reports nothing")
    func reportsASearch() throws {
        let sut = makeSUT(PhotoServiceStub())
        var searched: [String] = []
        sut.onSearch = { searched.append($0) }
        let bar = try #require(sut.navigationItem.searchController?.searchBar)

        bar.text = "  red car \n"
        bar.delegate?.searchBarSearchButtonClicked?(bar)
        bar.text = "   "
        bar.delegate?.searchBarSearchButtonClicked?(bar)

        #expect(searched == ["red car"])
    }

    @Test("typing alone searches for nothing: a search is a request, and they are counted", .timeLimit(.minutes(1)))
    func doesNotSearchWhileTyping() async throws {
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...3)]))
        var searched: [String] = []
        sut.onSearch = { searched.append($0) }
        let bar = try #require(sut.navigationItem.searchController?.searchBar)
        await waitUntil { sut.collectionView.numberOfSections == 1 }

        bar.text = "for"
        bar.delegate?.searchBar?(bar, textDidChange: "for")

        #expect(searched.isEmpty)
        // Neither of the two ways UIKit reports typing is listened to.
        #expect(sut.navigationItem.searchController?.searchResultsUpdater == nil)
        let listensToTyping = (bar.delegate as? NSObject)?
            .responds(to: #selector(UISearchBarDelegate.searchBar(_:textDidChange:)))
        #expect(listensToTyping == false)
    }

    @Test("a search that found nothing says so with the words, and offers no button", .timeLimit(.minutes(1)))
    func saysWhenNothingWasFound() async {
        let sut = makeSUT(PhotoServiceStub(), kind: .searchResults(query: "zzqx"))
        func covering() -> UIContentUnavailableConfiguration? {
            sut.contentUnavailableConfiguration as? UIContentUnavailableConfiguration
        }

        await waitUntil { covering()?.text == "No results for “zzqx”" }

        #expect(covering()?.button.title == nil)
    }

    @Test("an empty feed still offers to reload", .timeLimit(.minutes(1)))
    func offersReloadOnAnEmptyFeed() async {
        let sut = makeSUT(PhotoServiceStub())
        func covering() -> UIContentUnavailableConfiguration? {
            sut.contentUnavailableConfiguration as? UIContentUnavailableConfiguration
        }

        await waitUntil { covering()?.text == "No photos yet" }

        #expect(covering()?.button.title == "Reload")
    }
}
