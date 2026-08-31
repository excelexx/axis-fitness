import Foundation

// Behaviour checks for the repeatability surface, runnable without Xcode.
//
// The important ones here are the negative controls. An instrument that can
// only ever agree with you is not an instrument, and this module is full of
// code whose entire value is its ability to return an unwelcome answer:
// `notPredictive`, `inverted`, `withinNoise`, `notEstablished`. Each of those
// is driven with data that should produce it.

@main
struct VerifyRepeatability {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }

        func section(_ title: String) { print("\n\(title)") }

        // A deterministic generator, so a failure reproduces.
        struct Random {
            private var state: UInt32
            init(seed: UInt32) { state = seed }
            mutating func next() -> Double {
                state &+= 0x6D2B79F5
                var z = state
                z = (z ^ (z >> 15)) &* (z | 1)
                z ^= z &+ (z ^ (z >> 7)) &* (z | 61)
                return Double((z ^ (z >> 14)) & 0xFFFFFF) / Double(0x1000000)
            }
            mutating func gaussian() -> Double {
                let u1 = max(next(), 1e-9)
                return (-2 * log(u1)).squareRoot() * cos(2 * Double.pi * next())
            }
        }

        let epoch = Date(timeIntervalSince1970: 1_760_000_000)

        // MARK: - Harvest policy

        section("Harvest policy — the ask is rationed, and says why it is not asking")

        let ready = NoiseHarvest.Context(
            priorCaptureCount: 10, lastAskedAt: nil, usablePairCount: 0, optedOut: false)

        check("asks when the roll is under the sampling rate",
              NoiseHarvest.decide(context: ready, firstCaptureIsUsable: true,
                                  now: epoch, roll: 0.01) == .ask)
        check("does not ask when the roll is over",
              NoiseHarvest.decide(context: ready, firstCaptureIsUsable: true,
                                  now: epoch, roll: 0.99) == .skipNotSampled)
        check("never asks after an opt-out",
              NoiseHarvest.decide(
                context: NoiseHarvest.Context(priorCaptureCount: 99, optedOut: true),
                firstCaptureIsUsable: true, now: epoch, roll: 0.0) == .skipOptedOut)
        check("never asks on a person's first captures",
              NoiseHarvest.decide(
                context: NoiseHarvest.Context(priorCaptureCount: 1),
                firstCaptureIsUsable: true, now: epoch, roll: 0.0)
                == .skipTooEarly(priorCaptures: 1, needed: 3))
        check("never duplicates an unusable capture",
              NoiseHarvest.decide(context: ready, firstCaptureIsUsable: false,
                                  now: epoch, roll: 0.0) == .skipFirstCaptureUnusable)
        check("stops once the target is reached",
              NoiseHarvest.decide(
                context: NoiseHarvest.Context(priorCaptureCount: 99, usablePairCount: 20),
                firstCaptureIsUsable: true, now: epoch, roll: 0.0)
                == .skipTargetReached(pairs: 20))
        if case .skipCooldown = NoiseHarvest.decide(
            context: NoiseHarvest.Context(
                priorCaptureCount: 10, lastAskedAt: epoch.addingTimeInterval(-3600)),
            firstCaptureIsUsable: true, now: epoch, roll: 0.0) {
            check("respects the cooldown", true)
        } else {
            check("respects the cooldown", false)
        }
        check("the disabled policy never asks",
              NoiseHarvest.decide(context: ready, policy: .disabled,
                                  firstCaptureIsUsable: true, now: epoch, roll: 0.0).shouldAsk
                == false)

        // Over many rolls the realised rate should track the policy. A policy
        // that silently never fires is indistinguishable from a working one
        // without this.
        var asks = 0
        for index in 0..<1200 {
            let roll = Double(index) / 1200.0
            if NoiseHarvest.decide(context: ready, firstCaptureIsUsable: true,
                                   now: epoch, roll: roll).shouldAsk { asks += 1 }
        }
        let realised = Double(asks) / 1200.0
        check("realised sampling rate tracks the policy",
              abs(realised - NoiseHarvest.Policy.standard.samplingRate) < 0.01,
              String(format: "%.4f vs %.4f", realised,
                     NoiseHarvest.Policy.standard.samplingRate))

        // MARK: - Personal noise

        section("Personal noise — recovers a known SEM, and refuses when thin")

        func makePairs(count: Int, sigma: Double, seed: UInt32,
                       clean: Bool = true, interval: TimeInterval = 60)
            -> [PersonalNoise.Pair] {
            var random = Random(seed: seed)
            var pairs: [PersonalNoise.Pair] = []
            for index in 0..<count {
                let truth = 50 + random.gaussian() * 10
                let at = epoch.addingTimeInterval(Double(index) * 86_400)
                pairs.append(PersonalNoise.Pair(
                    firstAt: at,
                    secondAt: at.addingTimeInterval(interval),
                    first: ["redness": truth + random.gaussian() * sigma],
                    second: ["redness": truth + random.gaussian() * sigma],
                    bothCapturesClean: clean))
            }
            return pairs
        }

        let known = makePairs(count: 400, sigma: 3.0, seed: 11)
        if let estimate = PersonalNoise.estimate(measurand: "redness", from: known) {
            check("recovers the injected SEM within 10%",
                  abs(estimate.sem - 3.0) / 3.0 < 0.10,
                  String(format: "got %.4f, injected 3.0", estimate.sem))
            check("the SEM interval brackets the truth",
                  estimate.semLowerBound <= 3.0 && estimate.semUpperBound >= 3.0,
                  String(format: "[%.3f, %.3f]", estimate.semLowerBound, estimate.semUpperBound))
            check("SDC is 1.96*sqrt(2)*SEM",
                  abs(estimate.smallestDetectableChange - 1.959963984540054
                      * 2.0.squareRoot() * estimate.sem) < 1e-9)
            check("scope is recorded as within-session",
                  estimate.scope == .withinSession)
        } else {
            check("estimates from 400 pairs", false)
        }

        check("refuses to estimate from too few pairs",
              PersonalNoise.estimate(measurand: "redness",
                                     from: makePairs(count: 4, sigma: 3, seed: 5)) == nil)
        check("excludes pairs where a capture was not clean",
              PersonalNoise.estimate(
                measurand: "redness",
                from: makePairs(count: 30, sigma: 3, seed: 5, clean: false)) == nil)
        check("excludes pairs taken too far apart",
              PersonalNoise.estimate(
                measurand: "redness",
                from: makePairs(count: 30, sigma: 3, seed: 5, interval: 86_400)) == nil)
        check("returns nothing for a measurand that is not present",
              PersonalNoise.estimate(measurand: "absent", from: known) == nil)

        // A larger injected noise must produce a larger estimate. Monotonicity
        // is a weaker claim than accuracy and it is the one that would catch a
        // scale error the 10% check might absorb.
        let quiet = PersonalNoise.estimate(
            measurand: "redness", from: makePairs(count: 300, sigma: 1.0, seed: 21))
        let loud = PersonalNoise.estimate(
            measurand: "redness", from: makePairs(count: 300, sigma: 6.0, seed: 22))
        check("a noisier person gets a larger SEM",
              (quiet?.sem ?? 0) < (loud?.sem ?? 0),
              String(format: "%.3f vs %.3f", quiet?.sem ?? -1, loud?.sem ?? -1))

        // MARK: - Change reporting

        section("Change reporting — three answers, and no fourth")

        guard let noise = PersonalNoise.estimate(measurand: "redness", from: known) else {
            print("cannot continue without an estimate"); exit(1)
        }
        let sdc = noise.smallestDetectableChange

        let big = ChangeReport.of(previous: 50, current: 50 + sdc * 1.5,
                                  noise: noise, higherIsBetter: false)
        let small = ChangeReport.of(previous: 50, current: 50 + sdc * 0.4,
                                    noise: noise, higherIsBetter: false)
        let unknown = ChangeReport.of(previous: 50, current: 90,
                                      noise: nil, higherIsBetter: false)

        if case .detected(_, _, let direction) = big {
            check("a large rise in redness is reported as worse", direction == .worsened)
        } else {
            check("a large change is detected", false, "\(big)")
        }
        if case .withinNoise = small {
            check("a change within noise is not reported", true)
        } else {
            check("a change within noise is not reported", false, "\(small)")
        }
        if case .notEstablished = unknown {
            check("with no estimate the verdict is notEstablished, not withinNoise", true)
        } else {
            check("with no estimate the verdict is notEstablished", false, "\(unknown)")
        }
        check("a within-noise verdict shows no message",
              ChangeReport.message(for: small, measurand: "Redness") == nil)
        check("an unestablished verdict shows no message",
              ChangeReport.message(for: unknown, measurand: "Redness") == nil)
        check("a detected verdict does show a message",
              ChangeReport.message(for: big, measurand: "Redness") != nil)
        check("every verdict has an explanation behind a tap",
              !ChangeReport.explanation(for: small, measurand: "Redness").isEmpty
                && !ChangeReport.explanation(for: unknown, measurand: "Redness").isEmpty
                && !ChangeReport.explanation(for: big, measurand: "Redness").isEmpty)

        // Direction depends on the measurand, not on the sign. A rising
        // firmness score and a rising redness score point opposite ways.
        let firmnessUp = ChangeReport.of(previous: 50, current: 50 + sdc * 2,
                                         noise: noise, higherIsBetter: true)
        if case .detected(_, _, let direction) = firmnessUp {
            check("a rise in firmness is reported as better", direction == .improved)
        } else {
            check("a rise in firmness is detected", false)
        }

        // MARK: - Quality calibration

        section("Quality calibration — must be able to say the gate buys nothing")

        // Build pairs where the measurement error IS driven by a quality
        // statistic, and pairs where it is not. The instrument has to tell
        // them apart in both directions.
        func calibrationSet(coupled: Bool, seed: UInt32, count: Int = 120)
            -> ([PersonalNoise.Pair], [Date: QualityReport]) {
            var random = Random(seed: seed)
            var pairs: [PersonalNoise.Pair] = []
            var reports: [Date: QualityReport] = [:]
            for index in 0..<count {
                let at = epoch.addingTimeInterval(Double(index) * 3600)
                let second = at.addingTimeInterval(60)
                // Noise sigma ranges over the band the gate cares about.
                let sigmaA = 1.0 + random.next() * 6.0
                let sigmaB = 1.0 + random.next() * 6.0
                let driver = coupled ? max(sigmaA, sigmaB) : 2.0
                let truth = 50.0
                pairs.append(PersonalNoise.Pair(
                    firstAt: at, secondAt: second,
                    first: ["redness": truth + random.gaussian() * driver],
                    second: ["redness": truth + random.gaussian() * driver],
                    bothCapturesClean: true))
                for (date, sigma) in [(at, sigmaA), (second, sigmaB)] {
                    reports[date] = QualityReport(
                        findings: [],
                        statistics: ["noiseSigma": sigma],
                        workingEdge: 448,
                        assessedAt: date)
                }
            }
            return (pairs, reports)
        }

        let (coupledPairs, coupledReports) = calibrationSet(coupled: true, seed: 31)
        let coupledReading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: true,
            pairs: coupledPairs, qualityByCapture: coupledReports)
        check("detects a real quality-repeatability relationship",
              coupledReading.verdict == .predictive, coupledReading.summary)

        let (freePairs, freeReports) = calibrationSet(coupled: false, seed: 41)
        let freeReading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: true,
            pairs: freePairs, qualityByCapture: freeReports)
        check("reports notPredictive when the gate buys nothing",
              freeReading.verdict == .notPredictive, freeReading.summary)

        // The direction check: a statistic declared the wrong way round must
        // come back `inverted`, not `predictive`.
        let invertedReading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: false,
            pairs: coupledPairs, qualityByCapture: coupledReports)
        check("a backwards relationship is flagged, not counted as validation",
              invertedReading.verdict == .inverted, invertedReading.summary)

        let thin = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: true,
            pairs: Array(coupledPairs.prefix(6)), qualityByCapture: coupledReports)
        if case .insufficientData = thin.verdict {
            check("too few observations gives NOT MEASURED, not a null result", true)
        } else {
            check("too few observations gives NOT MEASURED", false, thin.summary)
        }

        check("an empty calibration reports NOT MEASURED",
              QualityCalibration.report([]).contains("NOT MEASURED"))
        check("the report names gates that buy nothing",
              QualityCalibration.report([freeReading]).contains("Buying nothing"))
        check("the report flags a backwards gate first",
              QualityCalibration.report([freeReading, invertedReading])
                .contains("BACKWARDS"))
        check("calibrateAll covers every gated statistic",
              QualityCalibration.calibrateAll(
                measurand: "redness", pairs: coupledPairs,
                qualityByCapture: coupledReports).count
                == QualityCalibration.gatedStatistics.count)

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
