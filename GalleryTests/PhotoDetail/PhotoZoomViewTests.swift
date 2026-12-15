@testable import Gallery
import Testing
import UIKit

@MainActor
@Suite("PhotoZoomView")
struct PhotoZoomViewTests {
    /// A zoom view laid out 300 points wide and 200 tall.
    private func makeSUT() -> PhotoZoomView {
        let sut = PhotoZoomView(frame: CGRect(x: 0, y: 0, width: 300, height: 200))
        sut.imageView.image = UIImage()
        sut.layoutIfNeeded()
        return sut
    }

    @Test("the picture starts fitted to the frame, whole")
    func startsFitted() {
        let sut = makeSUT()

        #expect(sut.imageView.frame == CGRect(x: 0, y: 0, width: 300, height: 200))
        #expect(sut.contentSize == CGSize(width: 300, height: 200))
        #expect(sut.isZoomedIn == false)
    }

    @Test("a pinch zooms the picture itself, up to two and a half times and never below the whole picture")
    func limitsThePinch() {
        let sut = makeSUT()

        #expect(sut.viewForZooming(in: sut) === sut.imageView)
        #expect(sut.minimumZoomScale == 1)
        #expect(sut.maximumZoomScale == 2.5)
    }

    @Test("a double tap zooms in twice on the tapped point, and a second one shows the whole picture again")
    func togglesZoomAtAPoint() {
        let sut = makeSUT()

        sut.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)

        #expect(sut.zoomScale == 2)
        // The tapped point is in the middle of the frame: (100, 80) doubled is (200, 160), less half the frame.
        #expect(sut.contentOffset == CGPoint(x: 50, y: 60))

        sut.toggleZoom(at: CGPoint(x: 10, y: 10), animated: false)

        #expect(sut.zoomScale == 1)
        #expect(sut.contentOffset == .zero)
    }

    @Test("it says when the picture becomes zoomed in and when it is whole again, once each")
    func reportsZoomedChanges() {
        let sut = makeSUT()
        var reports: [Bool] = []
        sut.onZoomedChange = { reports.append($0) }

        sut.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)
        sut.setZoomScale(2.5, animated: false)
        sut.zoomOut()
        sut.zoomOut()

        #expect(reports == [true, false])
    }

    @Test("a new size starts again from the whole picture")
    func fitsAgainAfterResizing() {
        let sut = makeSUT()
        var reports: [Bool] = []
        sut.onZoomedChange = { reports.append($0) }
        sut.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)

        sut.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
        sut.layoutIfNeeded()

        #expect(sut.isZoomedIn == false)
        #expect(sut.imageView.frame == CGRect(x: 0, y: 0, width: 200, height: 300))
        #expect(sut.contentSize == CGSize(width: 200, height: 300))
        #expect(sut.contentOffset == .zero)
        #expect(reports == [true, false])
    }

    @Test("a pinch let go a hair above the whole picture goes back to the whole picture")
    func snapsBackFromABarelyZoomedPicture() {
        let sut = makeSUT()
        UIView.performWithoutAnimation {
            sut.setZoomScale(1.05, animated: false)
            sut.scrollViewDidEndZooming(sut, with: sut.imageView, atScale: 1.05)
        }
        #expect(sut.zoomScale == 1)

        sut.setZoomScale(1.5, animated: false)
        sut.scrollViewDidEndZooming(sut, with: sut.imageView, atScale: 1.5)
        #expect(sut.zoomScale == 1.5)
    }

    @Test("without a picture there is nothing to zoom: a double tap and a pinch do nothing")
    func doesNotZoomWithoutAPicture() throws {
        let sut = makeSUT()
        sut.imageView.image = nil

        sut.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)

        #expect(sut.isZoomedIn == false)
        #expect(sut.gestureRecognizerShouldBegin(try #require(sut.pinchGestureRecognizer)) == false)
    }

    @Test("two taps, not one, zoom the picture")
    func listensForADoubleTap() {
        let sut = makeSUT()

        let taps = (sut.gestureRecognizers ?? []).compactMap { $0 as? UITapGestureRecognizer }

        #expect(taps.map(\.numberOfTapsRequired) == [2])
    }
}
