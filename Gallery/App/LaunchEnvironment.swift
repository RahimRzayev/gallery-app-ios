import Foundation

/// What this process was started for.
struct LaunchEnvironment {
    /// Environment variable the test scheme sets on the app that hosts the unit tests (see `project.yml`).
    static let unitTestHostFlag = "GALLERY_HOSTS_UNIT_TESTS"

    /// True when the app only exists to carry the unit tests. Its screens stay off, so a test run
    /// never talks to the real network or spends the Unsplash request quota.
    let isHostingUnitTests: Bool

    init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        isHostingUnitTests = environment[Self.unitTestHostFlag] == "YES"
    }
}
