@testable import Gallery
import Testing
import UIKit

@MainActor
@Suite("FavouriteButton")
struct FavouriteButtonTests {
    @Test("the heart starts empty and tells VoiceOver what it is")
    func startsEmpty() {
        let sut = FavouriteButton()

        #expect(!sut.isSelected)
        #expect(sut.accessibilityLabel == "Favourite")
        #expect(sut.accessibilityTraits.contains(.button))
        #expect(!sut.accessibilityTraits.contains(.selected))
    }

    @Test("a favourite shows as selected, to the eye and to VoiceOver", arguments: [true, false])
    func showsFavourite(animated: Bool) {
        let sut = FavouriteButton()

        sut.setFavourite(true, animated: animated)

        #expect(sut.isSelected)
        #expect(sut.accessibilityTraits.contains(.selected))
    }

    @Test("the touch target is never smaller than 44 points")
    func keepsTouchTarget() {
        let size = FavouriteButton().systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)

        #expect(size.width >= 44)
        #expect(size.height >= 44)
    }
}
