import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-79 (idé I11): skrivehjælpen finder sætningen før markøren. Ingen skærm og intet andet program.
@MainActor
final class WritingHelpTests: XCTestCase {
    func testLastSentenceBeforeCursor() {
        XCTAssertEqual(WritingHelpText.lastSentence(before: "Hej Mette. Tak for i går. Jeg kommer gerne på fredag"),
                       "Jeg kommer gerne på fredag")
        XCTAssertEqual(WritingHelpText.lastSentence(before: "Jeg har skrevet en mail. Den handler om festen. "),
                       "Den handler om festen.")
        XCTAssertEqual(WritingHelpText.lastSentence(before: "Kun ét ord"), "Kun ét ord")
    }

    func testStaysInTheParagraphOfTheCursor() {
        XCTAssertEqual(WritingHelpText.lastSentence(before: "Første afsnit.\n\nAndet afsnit uden punktum"), "Andet afsnit uden punktum")
        // Markøren på en tom linje under et afsnit: det sidste afsnit med tekst.
        XCTAssertEqual(WritingHelpText.lastSentence(before: "Første afsnit. Sidste sætning.\n\n"), "Sidste sætning.")
    }

    func testNothingWritten() {
        XCTAssertNil(WritingHelpText.lastSentence(before: ""))
        XCTAssertNil(WritingHelpText.lastSentence(before: "  \n\t "))
    }

    func testOffByDefaultWithOwnShortcut() throws {
        let name = "WritingHelpTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let settings = WritingHelpSettings(defaults: defaults)
        XCTAssertFalse(settings.isEnabled)
        XCTAssertEqual(settings.shortcut, WritingHelpSettings.standardShortcut)
        let others = [Shortcut.standard, ScreenTextSettings.standardShortcut, SpellingSettings.standardShortcut,
                      MailReplySettings.standardShortcut, MailReplySettings.standardSparringShortcut]
        XCTAssertFalse(others.contains(WritingHelpSettings.standardShortcut), "⌃⌥L må ikke være en anden genvej")
    }

    func testButtonOnlyWhenTurnedOn() throws {
        let name = "WritingHelpTests.bar"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let controls = ActionBarSettings(defaults: defaults)
        XCTAssertFalse(controls.visibleButtons(available: [.read]).contains(.writing))
        XCTAssertTrue(controls.visibleButtons(available: [.read, .writing]).contains(.writing))
    }
}
