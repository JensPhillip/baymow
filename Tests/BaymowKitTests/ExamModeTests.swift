import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-80: eksamenstilstand spærrer al AI og alt internet, undtagen det, brugeren tillader.
final class ExamModeTests: XCTestCase {
    private func freshDefaults(_ name: String = "ExamModeTests") throws -> UserDefaults {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: ExamGate.onKey)
        UserDefaults.standard.removeObject(forKey: ExamGate.allowedKey)
    }

    func testOffByDefaultAndEverythingAllowed() throws {
        let defaults = try freshDefaults()
        XCTAssertFalse(ExamGate.isOn(defaults))
        for feature in ExamFeature.allCases { XCTAssertTrue(ExamGate.permits(feature, defaults: defaults)) }
    }

    func testOnBlocksEverythingUntilAllowed() throws {
        let defaults = try freshDefaults()
        defaults.set(true, forKey: ExamGate.onKey)
        for feature in ExamFeature.allCases { XCTAssertFalse(ExamGate.permits(feature, defaults: defaults), feature.title) }
        defaults.set([ExamFeature.voiceDownload.rawValue], forKey: ExamGate.allowedKey)
        XCTAssertTrue(ExamGate.permits(.voiceDownload, defaults: defaults))
        XCTAssertFalse(ExamGate.permits(.mailReply, defaults: defaults))
    }

    @MainActor
    func testSettingsWriteWhatTheGateReads() throws {
        let defaults = try freshDefaults()
        let settings = ExamModeSettings(defaults: defaults)
        XCTAssertFalse(settings.isOn)
        XCTAssertTrue(settings.allowed.isEmpty)
        settings.isOn = true
        settings.allowed = [.sparring]
        XCTAssertTrue(ExamGate.isOn(defaults))
        XCTAssertEqual(ExamGate.allowed(defaults), [.sparring])
    }

    /// Selve netværkskaldet afvises – der sendes intet, heller ikke hvis en skærm har glemt at spørge.
    func testCloudCallIsRefusedBeforeAnythingIsSent() async throws {
        UserDefaults.standard.set(true, forKey: ExamGate.onKey)
        for feature in [ExamFeature.spellingCloud, .mailReply, .sparring] {
            let corrector = CloudSpellingCorrector(provider: .openai, key: "ikke-en-nøgle", examFeature: feature)
            do {
                _ = try await corrector.send(instructions: "x", prompt: "x", maxTokens: 1)
                XCTFail("\(feature) blev sendt under eksamen")
            } catch {
                XCTAssertEqual(error as? CloudSpellingError, .blockedByExam)
            }
        }
    }

    func testLocalLanguageModelIsNotUsedDuringExam() {
        UserDefaults.standard.set(true, forKey: ExamGate.onKey)
        XCTAssertNil(AppleSpellingModel.makeCorrector())
    }

    func testEveryFeatureUsesAIOrInternet() {
        for feature in ExamFeature.allCases {
            XCTAssertTrue(feature.usesAI || feature.usesInternet, feature.title)
            XCTAssertFalse(feature.title.isEmpty)
            XCTAssertFalse(feature.detail.isEmpty)
        }
    }
}
