@testable import Gallery
import Testing
import UIKit

/// The alert that asks for the name of a collection.
@MainActor
@Suite("UIAlertController text prompt")
struct TextPromptTests {
    private func makeSUT(text: String = "") -> UIAlertController {
        let sut = UIAlertController.textPrompt(
            title: "New Collection",
            text: text,
            placeholder: "Name",
            confirmTitle: "Create"
        ) { _ in }
        sut.loadViewIfNeeded()
        return sut
    }

    private func type(_ text: String, into sut: UIAlertController) throws {
        let field = try #require(sut.textFields?.first)
        field.text = text
        field.sendActions(for: .editingChanged)
    }

    @Test("the confirming button works only while the field holds more than blank space")
    func confirmsOnlyWithAName() throws {
        let sut = makeSUT()
        let confirm = try #require(sut.actions.first { $0.title == "Create" })
        #expect(confirm.isEnabled == false)

        try type("Nature", into: sut)
        #expect(confirm.isEnabled)

        try type("   ", into: sut)
        #expect(confirm.isEnabled == false)
    }

    @Test("a prompt that starts with a name can be confirmed at once, and offers a way out")
    func startsWithTheGivenText() throws {
        let sut = makeSUT(text: "Trips")

        #expect(sut.textFields?.first?.text == "Trips")
        #expect(sut.actions.map(\.title) == ["Cancel", "Create"])
        #expect(sut.actions.last?.isEnabled == true)
        #expect(sut.preferredAction === sut.actions.last)
    }
}
