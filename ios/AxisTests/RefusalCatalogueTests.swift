import Foundation
import XCTest

@testable import Axis

/// The refusal list.
///
/// `Tools/check-refusals.sh` is the stronger check and the one that runs
/// without Xcode: it compares the shipped ids against the `snr = "U"` rows of
/// `brownfield/expansion/question_corpus.py` in both directions. This suite
/// covers what that cannot — that each entry is actually usable as copy, and
/// that the one property the screen depends on holds.
///
/// Helpers are prefixed `Refusal` per the naming rule in CLAUDE.md.
final class RefusalCatalogueTests: XCTestCase {

    func testEveryRefusalIsCompleteEnoughToShow() {
        for refusal in RefusalCatalogue.all {
            XCTAssertFalse(refusal.id.isEmpty)
            XCTAssertFalse(refusal.question.isEmpty, refusal.id)
            // A refusal with no reason is the app giving up, which is the thing
            // this screen exists not to be.
            XCTAssertFalse(refusal.because.isEmpty, refusal.id)
            // And one with no redirect is a dead end. STATE.md item 5 is
            // explicit: "phrased as redirect not rejection".
            XCTAssertFalse(refusal.redirect.isEmpty, refusal.id)
        }
    }

    func testIdentifiersAreUnique() {
        let ids = RefusalCatalogue.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "duplicate corpus ids")
    }

    /// The screen renders one section per ground in `groundOrder` and drops any
    /// that is empty, so a ground missing from that list would silently hide
    /// its refusals — the app would decline those questions and never say why.
    func testEveryGroundInUseIsOrderedForDisplay() {
        let used = Set(RefusalCatalogue.all.map(\.ground.rawValue))
        let ordered = Set(RefusalCatalogue.groundOrder.map(\.rawValue))
        XCTAssertEqual(used.subtracting(ordered), [], "ground not in groundOrder")
        for ground in RefusalCatalogue.groundOrder {
            XCTAssertFalse(ground.summary.isEmpty, ground.rawValue)
        }
    }

    func testLookupFindsAKnownQuestionAndRejectsAnUnknownOne() {
        XCTAssertEqual(RefusalCatalogue.refusal(id: "N01")?.ground, .belowNoise)
        XCTAssertNil(RefusalCatalogue.refusal(id: "not-a-corpus-id"))
    }

    /// The catalogue is the app's public statement about its own limits, so its
    /// size is worth pinning: a silent drop would quietly re-enable an answer.
    /// The real guard is `make refusals`, which checks *which* ones.
    func testTheListCoversTheWholeUndetectableSet() {
        XCTAssertEqual(RefusalCatalogue.all.count, 26)
    }
}
