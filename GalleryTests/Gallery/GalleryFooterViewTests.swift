@testable import Gallery
import Testing
import UIKit

@MainActor
@Suite("GalleryFooterView")
struct GalleryFooterViewTests {
    private let sut = GalleryFooterView(frame: CGRect(x: 0, y: 0, width: 402, height: 64))

    /// The height the grid gives the footer: as tall as its content needs at the grid's width.
    private func fittedHeight() -> CGFloat {
        sut.systemLayoutSizeFitting(
            CGSize(width: 402, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    private func retryButton() throws -> UIButton {
        func buttons(in view: UIView) -> [UIButton] {
            view.subviews.flatMap { ($0 as? UIButton).map { [$0] } ?? buttons(in: $0) }
        }
        return try #require(buttons(in: sut).first)
    }

    @Test("while idle or loading the footer keeps one row of height, so the list does not jump", arguments: [
        GalleryViewState.NextPage.idle, .loading
    ])
    func keepsOneRowOfHeight(state: GalleryViewState.NextPage) {
        sut.show(state)

        #expect(fittedHeight() == 64)
    }

    @Test("a failed page makes the footer tall enough for its message and a retry button that is easy to hit")
    func growsToFitMessageAndButton() throws {
        sut.show(.failed(ErrorMessage(error: NetworkError.offline)))
        let height = fittedHeight()
        sut.frame.size.height = height
        sut.layoutIfNeeded()

        let button = try retryButton()
        #expect(button.isHidden == false)
        // 44 points is the smallest touch target Apple's guidelines allow.
        #expect(button.frame.height >= 44)
        #expect(height > 64)
    }

    @Test("the retry button is offered only after a failure", arguments: [
        GalleryViewState.NextPage.idle, .loading, .finished
    ])
    func hidesRetryWithoutFailure(state: GalleryViewState.NextPage) throws {
        sut.show(state)

        #expect(try retryButton().isHidden)
    }

    @Test("tapping the retry button asks for the page again")
    func retryButtonCallsBack() throws {
        var retryCount = 0
        sut.onRetry = { retryCount += 1 }
        sut.show(.failed(ErrorMessage(error: NetworkError.offline)))

        try retryButton().sendActions(for: .primaryActionTriggered)

        #expect(retryCount == 1)
    }
}
