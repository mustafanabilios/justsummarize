import XCTest
@testable import CoreLogic

final class WhatsNewTests: XCTestCase {
    func testUpdatingUserSeesTheSheetOnce() {
        XCTAssertEqual(WhatsNew.decide(current: "3.1", lastSeen: nil, hasOnboarded: true), .show)
        XCTAssertEqual(WhatsNew.decide(current: "3.1", lastSeen: "3.0", hasOnboarded: true), .show)
        XCTAssertEqual(WhatsNew.decide(current: "3.1", lastSeen: "3.1", hasOnboarded: true), .nothing)
    }

    func testNewInstallOnlyRecords() {
        XCTAssertEqual(WhatsNew.decide(current: "3.1", lastSeen: nil, hasOnboarded: false), .record)
    }

    func testVersionWithoutNotesOnlyRecords() {
        XCTAssertEqual(WhatsNew.decide(current: "9.9", lastSeen: "3.1", hasOnboarded: true), .record)
    }

    func testPatchVersionsReadTheirMinorNotes() {
        XCTAssertFalse(WhatsNew.notes(for: "3.1.2").isEmpty)
        XCTAssertEqual(WhatsNew.notes(for: "3.1.2"), WhatsNew.notes(for: "3.1"))
        XCTAssertTrue(WhatsNew.notes(for: "3").isEmpty)
    }

    func testEveryReleaseEndsWithPolish() {
        for (_, notes) in WhatsNew.releases { XCTAssertEqual(notes.last, .polish) }
    }
}
