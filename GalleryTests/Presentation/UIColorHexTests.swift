@testable import Gallery
import Testing
import UIKit

@Suite("UIColor from hex text")
struct UIColorHexTests {
    @Test("reads the red, green and blue parts of a colour written as #rrggbb")
    func readsHexColour() throws {
        let color = try #require(UIColor(hexString: "#ff8000"))

        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)

        #expect(red == 1)
        #expect(abs(green - 128.0 / 255.0) < 0.001)
        #expect(blue == 0)
        #expect(alpha == 1)
    }

    @Test(
        "text that is not a six-digit hex colour gives no colour",
        arguments: ["", "#fff", "#gggggg", "#ff8000ff", "red", "#+12345", "#-12345", "ff8000"]
    )
    func rejectsOtherText(text: String) {
        #expect(UIColor(hexString: text) == nil)
    }
}
