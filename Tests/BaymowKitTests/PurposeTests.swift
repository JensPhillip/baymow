import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-84: "Hvad skal du bruge Baymow til?" i velkomsten.
@MainActor
final class PurposeTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() async throws {
        let name = "PurposeTests"
        defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
    }

    private func make(alreadySetUp: Bool = false) -> PurposeSettings {
        PurposeSettings(defaults: defaults, spelling: SpellingSettings(defaults: defaults),
                        writing: WritingHelpSettings(defaults: defaults), screenText: ScreenTextSettings(defaults: defaults),
                        mail: MailReplySettings(defaults: defaults), alreadySetUp: alreadySetUp)
    }

    private func onFeatures(_ purposes: PurposeSettings) -> Set<PurposeFeature> {
        Set(PurposeFeature.allCases.filter { purposes.isOn($0) })
    }

    func testNothingChangesUntilTheUserChooses() {
        let purposes = make()
        XCTAssertNil(purposes.purpose)
        XCTAssertFalse(purposes.hasChosen)
        XCTAssertEqual(onFeatures(purposes), [], "alt ekstra er slået fra, som før")
        purposes.confirm()   // "Videre" uden valg gør ingenting
        XCTAssertFalse(purposes.hasChosen)
    }

    func testStudyHasNoMail() {
        let purposes = make()
        purposes.choose(.study)
        XCTAssertEqual(onFeatures(purposes), [.screenText, .writing, .spelling])
        XCTAssertFalse(purposes.mail.isEnabled)
        XCTAssertFalse(purposes.mail.sparringEnabled)
    }

    func testWorkIncludesMail() {
        let purposes = make()
        purposes.choose(.work)
        XCTAssertEqual(onFeatures(purposes), [.writing, .spelling, .mailReply, .sparring])
    }

    func testReadOnlyTurnsEverythingExtraOff() {
        let purposes = make()
        purposes.choose(.work)
        purposes.choose(.readOnly)
        XCTAssertEqual(onFeatures(purposes), [])
    }

    func testSwitchingFromWorkToStudyTurnsMailOff() {
        let purposes = make()
        purposes.choose(.work)
        purposes.choose(.study)
        XCTAssertEqual(onFeatures(purposes), [.screenText, .writing, .spelling])
    }

    func testUserCanAdjustAfterChoosing() {
        let purposes = make()
        purposes.choose(.study)
        purposes.set(.screenText, false)
        purposes.set(.mailReply, true)
        XCTAssertEqual(onFeatures(purposes), [.writing, .spelling, .mailReply])
    }

    func testChoiceIsStoredInTheFeaturesOwnSettings() {
        let purposes = make()
        purposes.choose(.study)
        purposes.confirm()
        XCTAssertTrue(purposes.hasChosen)
        // En ny opstart læser de samme indstillinger.
        XCTAssertTrue(SpellingSettings(defaults: defaults).isEnabled)
        XCTAssertTrue(ScreenTextSettings(defaults: defaults).isEnabled)
        XCTAssertFalse(MailReplySettings(defaults: defaults).isEnabled)
        let again = make()
        XCTAssertEqual(again.purpose, .study)
        XCTAssertTrue(again.hasChosen)
    }

    func testExistingUsersAreNotAskedAndKeepTheirFeatures() {
        MailReplySettings(defaults: defaults).isEnabled = true
        let purposes = make(alreadySetUp: true)
        XCTAssertTrue(purposes.hasChosen)
        XCTAssertNil(purposes.purpose)
        XCTAssertTrue(purposes.mail.isEnabled)
    }

    func testOnlyMailUsesInternet() {
        XCTAssertEqual(Set(PurposeFeature.allCases.filter(\.usesInternet)), [.mailReply, .sparring])
    }

    func testStepComesAfterVoiceAndBeforeButtons() {
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false,
                                              hasChosenPurpose: false, hasChosenControls: false, hasRead: false), .purpose)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: false, skippedVoice: false,
                                              hasChosenPurpose: false, hasRead: false), .voice)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false,
                                              hasChosenPurpose: true, hasChosenControls: false, hasRead: false), .controls)
    }

    // MARK: AP-85 – siden Funktioner og skjulte sider

    func testSpellingAndMailPagesAreHiddenWhenOff() {
        XCTAssertEqual(MainPage.visibleMainPages(spelling: false, mail: false, current: .start),
                       [.start, .features, .reading, .display])
        XCTAssertEqual(MainPage.visibleMainPages(spelling: true, mail: true, current: .start), MainPage.mainPages)
        XCTAssertEqual(MainPage.visibleMainPages(spelling: true, mail: false, current: .start),
                       [.start, .features, .reading, .display, .spelling])
    }

    func testPageStaysWhileYouAreOnIt() {
        // Slår man mail fra på siden Mail, forsvinder siden ikke under en.
        XCTAssertTrue(MainPage.visibleMainPages(spelling: false, mail: false, current: .mail).contains(.mail))
        XCTAssertTrue(MainPage.visibleMainPages(spelling: false, mail: false, current: .spelling).contains(.spelling))
    }

    func testFeaturesPageIsAMainPage() {
        XCTAssertFalse(MainPage.features.isSetting)
        XCTAssertEqual(MainPage.mainPages.prefix(2), [.start, .features])
    }

    func testExplanationIsPlainDanish() {
        XCTAssertEqual(DanishTextNormalizer.normalize(PurposeSettings.explanation), PurposeSettings.explanation)
    }
}
