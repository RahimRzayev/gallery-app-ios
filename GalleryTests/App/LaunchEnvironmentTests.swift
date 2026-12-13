import Foundation
@testable import Gallery
import Testing

@Suite("LaunchEnvironment")
struct LaunchEnvironmentTests {
    @Test("a normal launch starts the user interface")
    func normalLaunchStartsInterface() {
        #expect(LaunchEnvironment(environment: [:]).isHostingUnitTests == false)
    }

    @Test("a launch flagged as hosting the unit tests does not")
    func flaggedLaunchIsRecognised() {
        let environment = [LaunchEnvironment.unitTestHostFlag: "YES"]

        #expect(LaunchEnvironment(environment: environment).isHostingUnitTests)
    }

    @Test("the test scheme sets that flag, so running the tests never loads photos from the real network")
    func testSchemeSetsTheFlag() {
        #expect(LaunchEnvironment().isHostingUnitTests)
    }
}
