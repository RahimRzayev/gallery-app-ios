import Foundation
import os

/// A clock for tests: every reading is one second later than the one before.
final class TickingClock: Sendable {
    private let seconds = OSAllocatedUnfairLock(initialState: 0.0)

    @Sendable
    func now() -> Date {
        Date(timeIntervalSinceReferenceDate: seconds.withLock { seconds in
            seconds += 1
            return seconds
        })
    }
}
