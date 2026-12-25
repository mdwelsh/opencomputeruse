import ApplicationServices
import XCTest
@testable import ComputerUseHelper

final class OtherSpaceWindowTests: XCTestCase {
    private let frame = CGRect(x: -100, y: 50, width: 900, height: 500)
    private var record: [String: Any] {
        [kCGWindowNumber as String: 42, kCGWindowOwnerPID as String: 101,
         kCGWindowLayer as String: 0, kCGWindowAlpha as String: 1.0,
         kCGWindowBounds as String: frame.dictionaryRepresentation]
    }

    func testRequiresPinnedOffscreenWindowInSameProcess() throws {
        // Window Server may omit kCGWindowIsOnscreen instead of returning false.
        let window = try XCTUnwrap(OtherSpaceWindow(record: record, pin: 42, processID: 101))
        XCTAssertEqual(window.frame, frame)
        XCTAssertNil(OtherSpaceWindow(record: record, pin: 43, processID: 101))
        XCTAssertNil(OtherSpaceWindow(record: record, pin: 42, processID: 102))
        for (key, value) in [(kCGWindowIsOnscreen, true as Any), (kCGWindowAlpha, 0),
                             (kCGWindowLayer, 3), (kCGWindowBounds, CGRect.zero.dictionaryRepresentation)] {
            var changed = record
            changed[key as String] = value
            XCTAssertNil(OtherSpaceWindow(record: changed, pin: 42, processID: 101))
        }
    }

    func testNoFrameFallbackOrAmbiguousRootsAcrossSpaces() throws {
        let window = try XCTUnwrap(OtherSpaceWindow(record: record, pin: 42, processID: 101))
        let ids: [String: CGWindowID] = ["other": 41, "target": 42, "ambiguous": 42]
        func match(_ roots: [String]) -> String? {
            window.root(in: roots, windowID: { ids[$0] }, equal: ==)
        }
        XCTAssertNil(match(["other", "unidentified"]))
        XCTAssertNil(match(["target", "ambiguous"]))
        XCTAssertEqual(match(["other", "target", "target"]), "target") // Main and focused agree.
    }

    func testRejectsWrongOwnerHiddenMinimizedLockedAndUnknownState() throws {
        let window = try XCTUnwrap(OtherSpaceWindow(record: record, pin: 42, processID: 101))
        XCTAssertTrue(window.permits(owner: 101, hidden: false, minimized: false, locked: false))
        XCTAssertFalse(window.permits(owner: 102, hidden: false, minimized: false, locked: false))
        for state in [true, nil] {
            XCTAssertFalse(window.permits(owner: 101, hidden: state, minimized: false, locked: false))
            XCTAssertFalse(window.permits(owner: 101, hidden: false, minimized: state, locked: false))
            XCTAssertFalse(window.permits(owner: 101, hidden: false, minimized: false, locked: state))
        }
    }
}
