import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-84, AP-87 og AP-98: brugeren slår selv hver del til og fra. Skole, Studie, Arbejde og Bare læse op er kun eksempler.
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

    // MARK: Helt frit valg

    func testNothingIsOnUntilTheUserChooses() {
        let purposes = make()
        XCTAssertEqual(purposes.features, [], "alt ekstra er slået fra, som før")
        XCTAssertNil(purposes.example)
        XCTAssertFalse(purposes.hasChosen)
    }

    /// Alle blandinger kan vælges, og de er der stadig efter en genstart.
    func testEveryCombinationIsPossibleAndRemembered() {
        let all = PurposeFeature.allCases
        let purposes = make()
        for mask in 0..<(1 << all.count) {
            let wanted = Set(all.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element))
            for feature in all { purposes.set(feature, wanted.contains(feature)) }
            XCTAssertEqual(purposes.features, wanted)
            if mask % 9 == 0 { XCTAssertEqual(make().features, wanted, "efter en genstart") }
        }
    }

    func testEverythingOnAndOffAtOnce() {
        let purposes = make()
        purposes.setAll(true)
        XCTAssertEqual(purposes.features, Set(PurposeFeature.allCases))
        purposes.setAll(false)
        XCTAssertEqual(purposes.features, [])
    }

    func testChoosingNothingExtraIsAlsoAChoice() {
        let purposes = make()
        purposes.confirm()
        XCTAssertTrue(purposes.hasChosen)
        XCTAssertTrue(make().hasChosen)
        XCTAssertEqual(make(alreadySetUp: true).features, [], "siden Eksamen må ikke dukke op af sig selv efter velkomsten")
    }

    // MARK: Eksemplerne

    func testExamplesSetTheSwitches() {
        let purposes = make()
        purposes.setAll(true)
        for example in UsePurpose.allCases {
            purposes.use(example)
            XCTAssertEqual(purposes.features, example.features)
            XCTAssertEqual(purposes.example, example)
            XCTAssertEqual(make().example, example, "efter en genstart")
        }
        XCTAssertEqual(UsePurpose.readOnly.features, [])
    }

    func testAnExampleIsOnlyAStart() {
        let purposes = make()
        purposes.use(.school)
        purposes.set(.mailReply, true)
        purposes.set(.spelling, false)
        XCTAssertEqual(purposes.features, [.screenText, .writing, .mailReply, .exam])
        XCTAssertNil(purposes.example, "brugeren har nu sin egen blanding")
        purposes.set(.mailReply, false)
        purposes.set(.spelling, true)
        XCTAssertEqual(purposes.example, .school)
    }

    /// Internet er altid brugerens eget valg.
    func testNoExampleTurnsInternetOn() {
        XCTAssertEqual(Set(PurposeFeature.allCases.filter(\.usesInternet)), [.mailReply, .sparring])
        for example in UsePurpose.allCases {
            XCTAssertFalse(example.features.contains(where: \.usesInternet))
            let purposes = make()
            purposes.use(example)
            XCTAssertFalse(purposes.spelling.cloudEnabled)
        }
    }

    func testTheSchoolExampleTurnsInternetSpellingOff() {
        let purposes = make()
        purposes.spelling.cloudEnabled = true
        purposes.spelling.level = .clarity
        purposes.use(.work)
        XCTAssertTrue(purposes.spelling.cloudEnabled)
        purposes.use(.school)
        XCTAssertFalse(purposes.spelling.cloudEnabled)
        XCTAssertNotEqual(purposes.spelling.level, .clarity)
        purposes.spelling.cloudEnabled = true
        XCTAssertTrue(purposes.spelling.cloudEnabled, "man kan selv slå det til igen")
    }

    // MARK: Dem, der allerede bruger Baymow

    func testExistingUsersKeepEverything() {
        MailReplySettings(defaults: defaults).isEnabled = true
        let purposes = make(alreadySetUp: true)
        XCTAssertTrue(purposes.hasChosen)
        XCTAssertEqual(purposes.features, [.mailReply, .exam])
    }

    func testOldChoicesStillDecideWhetherExamIsShown() {
        for (old, shown) in [(["school"], true), (["study", "work"], true), (["work"], false), (["readOnly"], false)] {
            defaults.set(old, forKey: "usePurposes")
            XCTAssertEqual(make(alreadySetUp: true).showsExamPage, shown, "\(old)")
        }
        defaults.removeObject(forKey: "usePurposes")
        defaults.set("study", forKey: "usePurpose")
        XCTAssertTrue(make(alreadySetUp: true).showsExamPage)
        defaults.set("work", forKey: "usePurpose")
        XCTAssertFalse(make(alreadySetUp: true).showsExamPage)
    }

    // MARK: Eksamen

    func testExamModeCanAlwaysBeTurnedOff() {
        let purposes = make()
        purposes.set(.exam, false)
        XCTAssertFalse(purposes.offersExam(examIsOn: false))
        XCTAssertTrue(purposes.offersExam(examIsOn: true), "slået til skal den altid kunne ses")
        XCTAssertTrue(MainPage.visibleSettingsPages(ai: false, exam: false, current: .exam).contains(.exam))
    }

    /// Kontakten viser kun siden. Den må aldrig se ud, som om den slår eksamenstilstand til.
    func testShowingTheExamPageDoesNotTurnExamModeOn() {
        let purposes = make()
        purposes.set(.exam, true)
        XCTAssertFalse(ExamGate.isOn(defaults))
        XCTAssertTrue(PurposeFeature.exam.title.contains("siden"))
    }

    func testExceptionsFollowWhatIsOn() {
        let purposes = make()
        func exceptions(_ allowed: Set<ExamFeature> = []) -> [ExamFeature] {
            ExamModeSettingsPage.visibleExceptions(allowed: allowed, offers: purposes.offersException)
        }
        XCTAssertEqual(exceptions(), [.voiceDownload])
        purposes.set(.spelling, true)
        XCTAssertEqual(exceptions(), [.localAI, .voiceDownload])
        purposes.spelling.cloudEnabled = true
        purposes.setAll(true)
        XCTAssertEqual(exceptions(), ExamFeature.allCases.filter { $0 != .aiVoice }, "AI-stemmer vises først, når der er hentet en")
        purposes.hasAIVoice = { true }
        XCTAssertEqual(exceptions(), ExamFeature.allCases)
        purposes.hasAIVoice = { false }
        purposes.setAll(false)
        XCTAssertEqual(exceptions(Set(ExamFeature.allCases)), ExamFeature.allCases, "en tilladt undtagelse vises altid")
    }

    // MARK: Velkomsten

    func testStepComesAfterVoiceAndBeforeButtons() {
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false,
                                              hasChosenPurpose: false, hasChosenControls: false, hasRead: false), .purpose)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: false, skippedVoice: false,
                                              hasChosenPurpose: false, hasRead: false), .voice)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false,
                                              hasChosenPurpose: true, hasChosenControls: false, hasRead: false), .controls)
    }

    // MARK: Siderne

    func testSpellingAndMailPagesAreHiddenWhenOff() {
        XCTAssertEqual(MainPage.visibleMainPages(spelling: false, mail: false, current: .start), [.start, .reading, .display])
        XCTAssertEqual(MainPage.visibleMainPages(spelling: true, mail: true, current: .start), MainPage.mainPages)
        XCTAssertEqual(MainPage.visibleMainPages(spelling: true, mail: false, current: .start), [.start, .reading, .display, .spelling])
        // Slår man mail fra på siden Mail, forsvinder siden ikke under en.
        XCTAssertTrue(MainPage.visibleMainPages(spelling: false, mail: false, current: .mail).contains(.mail))
        XCTAssertTrue(MainPage.visibleMainPages(spelling: false, mail: false, current: .spelling).contains(.spelling))
    }

    func testFeaturesAndIconAreUnderSettings() {
        XCTAssertEqual(MainPage.settingsPages.prefix(2), [.features, .icon])
        XCTAssertEqual(MainPage.visibleSettingsPages(ai: false, exam: false, current: .features),
                       [.features, .icon, .shortcut, .buttons, .voices])
    }

    func testExplanationIsPlainDanish() {
        XCTAssertEqual(DanishTextNormalizer.normalize(PurposeSettings.explanation), PurposeSettings.explanation)
    }
}
