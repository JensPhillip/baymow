import XCTest
@testable import BaymowKit
import BaymowCore

/// Brugerens ønske 30. november 2026: afspilleren lukker selv, når teksten er læst færdig. Til som standard.
final class PlayerAutoCloseTests: XCTestCase {
    private func freshDefaults() throws -> UserDefaults {
        let name = "PlayerAutoCloseTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testOnByDefault() throws {
        XCTAssertTrue(PlayerAutoClose.isEnabled(try freshDefaults()))
    }

    func testClosesOnlyWhenReadToTheEnd() throws {
        let defaults = try freshDefaults()
        XCTAssertTrue(PlayerAutoClose.shouldClose(after: .finished, defaults: defaults))
        for state: ReadingSessionManager.State in [.idle, .speaking, .paused, .stopped] {
            XCTAssertFalse(PlayerAutoClose.shouldClose(after: state, defaults: defaults), "\(state)")
        }
    }

    func testCanBeTurnedOff() throws {
        let defaults = try freshDefaults()
        defaults.set(false, forKey: PlayerAutoClose.key)
        XCTAssertFalse(PlayerAutoClose.shouldClose(after: .finished, defaults: defaults))
    }
}
