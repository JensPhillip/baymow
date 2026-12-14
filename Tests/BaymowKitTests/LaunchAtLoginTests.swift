import XCTest
@testable import BaymowKit

/// AP-82: åbn Baymow, når Macen starter. Testene bruger en efterligning, så Macens rigtige liste ikke røres.
@MainActor
final class LaunchAtLoginTests: XCTestCase {
    private final class FakeLoginItem: LoginItemService {
        var state: LaunchAtLogin.State = .off
        var stateAfterRegister: LaunchAtLogin.State = .on
        var registerError: Error?
        var unregisterError: Error?
        var registerCalls = 0
        var unregisterCalls = 0

        func register() throws {
            registerCalls += 1
            if let registerError { throw registerError }
            state = stateAfterRegister
        }

        func unregister() throws {
            unregisterCalls += 1
            if let unregisterError { throw unregisterError }
            state = .off
        }
    }

    private struct Refused: Error {}

    func testOffByDefaultAndNothingIsRegistered() {
        let service = FakeLoginItem()
        let model = LaunchAtLogin(service: service)
        XCTAssertFalse(model.isOn)
        XCTAssertFalse(model.failed)
        XCTAssertEqual(service.registerCalls, 0)
        XCTAssertEqual(service.unregisterCalls, 0)
    }

    func testTurnOnAndOff() {
        let service = FakeLoginItem()
        let model = LaunchAtLogin(service: service)
        model.set(true)
        XCTAssertEqual(model.state, .on)
        XCTAssertEqual(service.registerCalls, 1)
        model.set(false)
        XCTAssertEqual(model.state, .off)
        XCTAssertEqual(service.unregisterCalls, 1)
        XCTAssertFalse(model.failed)
    }

    func testFollowsWhatTheMacAlreadySays() {
        let service = FakeLoginItem()
        service.state = .on
        XCTAssertTrue(LaunchAtLogin(service: service).isOn)
    }

    func testWaitingForApprovalShowsAsOn() {
        let service = FakeLoginItem()
        service.stateAfterRegister = .needsApproval
        let model = LaunchAtLogin(service: service)
        model.set(true)
        XCTAssertEqual(model.state, .needsApproval)
        XCTAssertTrue(model.isOn)
        XCTAssertFalse(model.failed)
    }

    func testRefusalLeavesTheSwitchOffAndSaysSo() {
        let service = FakeLoginItem()
        service.registerError = Refused()
        let model = LaunchAtLogin(service: service)
        model.set(true)
        XCTAssertFalse(model.isOn)
        XCTAssertTrue(model.failed)
    }

    func testErrorIsIgnoredWhenTheChangeWentThrough() {
        let service = FakeLoginItem()
        service.state = .on
        service.registerError = Refused()   // macOS: "allerede slået til"
        let model = LaunchAtLogin(service: service)
        model.set(true)
        XCTAssertTrue(model.isOn)
        XCTAssertFalse(model.failed)
    }

    func testRefreshPicksUpAChangeMadeInSystemSettings() {
        let service = FakeLoginItem()
        let model = LaunchAtLogin(service: service)
        model.set(true)
        service.state = .off   // brugeren fjernede Baymow i Systemindstillinger
        model.refresh()
        XCTAssertFalse(model.isOn)
    }

    /// Uden for en rigtig app (som her i testen) melder macOS "ikke slået til" – læsningen må ikke ændre noget.
    func testReadingTheRealStateChangesNothing() {
        XCTAssertNotEqual(SystemLoginItem().state, .needsApproval)
    }
}
