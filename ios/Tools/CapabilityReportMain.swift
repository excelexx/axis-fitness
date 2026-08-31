import Foundation

// Prints what this build can and cannot answer.
//
// Generated from the corpus and from MeasurementPrimitive.isImplemented rather
// than maintained by hand, because a hand-written capability list is correct on
// the day it is written and drifts silently after, and nothing fails when it
// does. STATE.md records that shape of failure repeatedly.
//
// Run by `make report`.

@main
struct CapabilityReportMain {
    static func main() {
        print(CapabilityReport.text())
        if let next = CapabilityReport.nextPrimitive() {
            print("")
            print("Next primitive by leverage: \(next.primitive.rawValue) — "
                  + "\(next.primitive.label)")
            // Blocking count and unlock count are different numbers, and
            // reporting the first as the second is the flattering error every
            // roadmap slide makes. Both are printed.
            print("  unlocks \(next.unlocks) questions on its own; more in "
                  + "combination with others")
        }
    }
}
