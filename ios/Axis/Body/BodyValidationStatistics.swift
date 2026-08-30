import Foundation

/// One paired observation. Difference direction is always `estimate - reference`.
struct BodyValidationMeasurementPair: Codable, Hashable {
    let estimate: Double
    let reference: Double
}

enum BodyValidationStatisticState: String, Codable, Hashable {
    case available
    case insufficientData
    case invalidInput
    case notRequested
}

enum BodyValidationStatisticReason: String, Codable, Hashable {
    case requiresAtLeastOnePair
    case requiresAtLeastTwoPairs
    case nonFiniteMeasurement
    case numericOverflow
    case repeatabilityNotSupplied
    case repeatabilityRequiresAtLeastTwoSamples
    case repeatabilityRequiresAtLeastTwoSubjects
    case repeatabilitySubjectRequiresTwoMeasurements
    case duplicateRepeatabilitySubjectID
    case nonFiniteRepeatabilityValue
    case negativeStandardDeviation
    case reliabilityOutsideZeroToOne
}

struct BodyScalarValidationStatistic: Codable, Hashable {
    let state: BodyValidationStatisticState
    let value: Double?
    let reason: BodyValidationStatisticReason?
    let requiredSampleCount: Int?
    let actualSampleCount: Int
}

/// Conventional agreement limits using the sample SD of paired differences:
/// bias ± 1.96 × SD. This is descriptive output, not proof of agreement.
struct BodyBlandAltman95Statistics: Codable, Hashable {
    let state: BodyValidationStatisticState
    let bias: Double?
    let sampleStandardDeviation: Double?
    let lowerLimit: Double?
    let upperLimit: Double?
    let reason: BodyValidationStatisticReason?
    let requiredSampleCount: Int
    let actualSampleCount: Int
}

struct BodyRepeatabilitySubjectSeries: Codable, Hashable, Identifiable {
    let subjectID: String
    let measurements: [Double]

    var id: String { subjectID }
}

/// SEM can be derived either from an externally calculated sample SD and
/// reliability coefficient, or from pooled within-subject variation in raw
/// repeated measurements. The chosen method is retained in the result.
enum BodyRepeatabilityInputs: Codable, Hashable {
    case sampleSDAndReliability(
        sampleCount: Int,
        sampleStandardDeviation: Double,
        reliabilityCoefficient: Double
    )
    case repeatedMeasurements(subjects: [BodyRepeatabilitySubjectSeries])
}

enum BodyRepeatabilityMethod: String, Codable, Hashable {
    /// SEM = sample SD × sqrt(1 − reliability coefficient).
    case sampleSDAndReliability
    /// SEM = pooled within-subject sample SD.
    case pooledWithinSubjectStandardDeviation
}

struct BodyRepeatabilityStatistics: Codable, Hashable {
    let state: BodyValidationStatisticState
    let method: BodyRepeatabilityMethod?
    let standardErrorOfMeasurement: Double?
    /// MDC95 = 1.96 × sqrt(2) × SEM.
    let minimumDetectableChange95: Double?
    let inputSampleCount: Int
    let subjectCount: Int?
    let degreesOfFreedom: Int?
    let reason: BodyValidationStatisticReason?
}

/// Deterministic descriptive statistics for one metric, route, algorithm
/// version, and pre-registered cohort slice. It contains no pass/fail threshold
/// and must not be interpreted as a validation claim by itself.
struct BodyValidationStatisticsResult: Codable, Hashable {
    let sampleCount: Int
    let meanAbsoluteError: BodyScalarValidationStatistic
    let rootMeanSquareError: BodyScalarValidationStatistic
    /// Mean signed difference, estimate minus reference.
    let bias: BodyScalarValidationStatistic
    /// Sample SD (n − 1 denominator) of signed paired differences.
    let differenceSampleStandardDeviation: BodyScalarValidationStatistic
    let blandAltman95: BodyBlandAltman95Statistics
    let repeatability: BodyRepeatabilityStatistics
}

enum BodyValidationStatisticsCalculator {
    private static let blandAltmanMultiplier = 1.96
    private static let mdc95Multiplier = 1.96 * 2.0.squareRoot()

    static func calculate(
        pairs: [BodyValidationMeasurementPair],
        repeatability: BodyRepeatabilityInputs? = nil
    ) -> BodyValidationStatisticsResult {
        let count = pairs.count
        guard !pairs.contains(where: {
            !$0.estimate.isFinite || !$0.reference.isFinite
        }) else {
            return invalidAgreementResult(
                sampleCount: count,
                reason: .nonFiniteMeasurement,
                repeatability: calculateRepeatability(repeatability)
            )
        }

        guard !pairs.isEmpty else {
            return BodyValidationStatisticsResult(
                sampleCount: 0,
                meanAbsoluteError: unavailableScalar(
                    state: .insufficientData,
                    reason: .requiresAtLeastOnePair,
                    required: 1,
                    actual: 0
                ),
                rootMeanSquareError: unavailableScalar(
                    state: .insufficientData,
                    reason: .requiresAtLeastOnePair,
                    required: 1,
                    actual: 0
                ),
                bias: unavailableScalar(
                    state: .insufficientData,
                    reason: .requiresAtLeastOnePair,
                    required: 1,
                    actual: 0
                ),
                differenceSampleStandardDeviation: unavailableScalar(
                    state: .insufficientData,
                    reason: .requiresAtLeastTwoPairs,
                    required: 2,
                    actual: 0
                ),
                blandAltman95: unavailableBlandAltman(
                    reason: .requiresAtLeastTwoPairs,
                    actual: 0
                ),
                repeatability: calculateRepeatability(repeatability)
            )
        }

        let differences = pairs.map { $0.estimate - $0.reference }
        guard differences.allSatisfy(\.isFinite) else {
            return invalidAgreementResult(
                sampleCount: count,
                reason: .numericOverflow,
                repeatability: calculateRepeatability(repeatability)
            )
        }

        let biasValue = differences.reduce(0, +) / Double(count)
        let maeValue = differences.reduce(0) { $0 + abs($1) } / Double(count)
        let meanSquareError = differences.reduce(0) { $0 + ($1 * $1) } / Double(count)
        let rmseValue = meanSquareError.squareRoot()
        guard biasValue.isFinite, maeValue.isFinite, rmseValue.isFinite else {
            return invalidAgreementResult(
                sampleCount: count,
                reason: .numericOverflow,
                repeatability: calculateRepeatability(repeatability)
            )
        }

        let mae = availableScalar(value: maeValue, actual: count)
        let rmse = availableScalar(value: rmseValue, actual: count)
        let bias = availableScalar(value: biasValue, actual: count)

        guard count >= 2 else {
            return BodyValidationStatisticsResult(
                sampleCount: count,
                meanAbsoluteError: mae,
                rootMeanSquareError: rmse,
                bias: bias,
                differenceSampleStandardDeviation: unavailableScalar(
                    state: .insufficientData,
                    reason: .requiresAtLeastTwoPairs,
                    required: 2,
                    actual: count
                ),
                blandAltman95: unavailableBlandAltman(
                    reason: .requiresAtLeastTwoPairs,
                    actual: count
                ),
                repeatability: calculateRepeatability(repeatability)
            )
        }

        let squaredDeviations = differences.reduce(0) { partial, difference in
            let deviation = difference - biasValue
            return partial + deviation * deviation
        }
        let sampleSD = (squaredDeviations / Double(count - 1)).squareRoot()
        let lowerLimit = biasValue - blandAltmanMultiplier * sampleSD
        let upperLimit = biasValue + blandAltmanMultiplier * sampleSD
        guard sampleSD.isFinite, lowerLimit.isFinite, upperLimit.isFinite else {
            return invalidAgreementResult(
                sampleCount: count,
                reason: .numericOverflow,
                repeatability: calculateRepeatability(repeatability)
            )
        }

        return BodyValidationStatisticsResult(
            sampleCount: count,
            meanAbsoluteError: mae,
            rootMeanSquareError: rmse,
            bias: bias,
            differenceSampleStandardDeviation: availableScalar(
                value: sampleSD,
                actual: count
            ),
            blandAltman95: BodyBlandAltman95Statistics(
                state: .available,
                bias: biasValue,
                sampleStandardDeviation: sampleSD,
                lowerLimit: lowerLimit,
                upperLimit: upperLimit,
                reason: nil,
                requiredSampleCount: 2,
                actualSampleCount: count
            ),
            repeatability: calculateRepeatability(repeatability)
        )
    }

    private static func calculateRepeatability(
        _ inputs: BodyRepeatabilityInputs?
    ) -> BodyRepeatabilityStatistics {
        guard let inputs else {
            return BodyRepeatabilityStatistics(
                state: .notRequested,
                method: nil,
                standardErrorOfMeasurement: nil,
                minimumDetectableChange95: nil,
                inputSampleCount: 0,
                subjectCount: nil,
                degreesOfFreedom: nil,
                reason: .repeatabilityNotSupplied
            )
        }

        switch inputs {
        case let .sampleSDAndReliability(sampleCount, sampleSD, reliability):
            guard sampleCount >= 2 else {
                return invalidRepeatability(
                    method: .sampleSDAndReliability,
                    sampleCount: sampleCount,
                    reason: .repeatabilityRequiresAtLeastTwoSamples
                )
            }
            guard sampleSD.isFinite, reliability.isFinite else {
                return invalidRepeatability(
                    method: .sampleSDAndReliability,
                    sampleCount: sampleCount,
                    reason: .nonFiniteRepeatabilityValue
                )
            }
            guard sampleSD >= 0 else {
                return invalidRepeatability(
                    method: .sampleSDAndReliability,
                    sampleCount: sampleCount,
                    reason: .negativeStandardDeviation
                )
            }
            guard (0...1).contains(reliability) else {
                return invalidRepeatability(
                    method: .sampleSDAndReliability,
                    sampleCount: sampleCount,
                    reason: .reliabilityOutsideZeroToOne
                )
            }

            let sem = sampleSD * (1 - reliability).squareRoot()
            return availableRepeatability(
                method: .sampleSDAndReliability,
                sem: sem,
                sampleCount: sampleCount,
                subjectCount: nil,
                degreesOfFreedom: sampleCount - 1
            )

        case let .repeatedMeasurements(subjects):
            guard subjects.count >= 2 else {
                return invalidRepeatability(
                    method: .pooledWithinSubjectStandardDeviation,
                    sampleCount: subjects.reduce(0) { $0 + $1.measurements.count },
                    subjectCount: subjects.count,
                    reason: .repeatabilityRequiresAtLeastTwoSubjects
                )
            }
            guard Set(subjects.map(\.subjectID)).count == subjects.count else {
                return invalidRepeatability(
                    method: .pooledWithinSubjectStandardDeviation,
                    sampleCount: subjects.reduce(0) { $0 + $1.measurements.count },
                    subjectCount: subjects.count,
                    reason: .duplicateRepeatabilitySubjectID
                )
            }
            guard subjects.allSatisfy({ $0.measurements.count >= 2 }) else {
                return invalidRepeatability(
                    method: .pooledWithinSubjectStandardDeviation,
                    sampleCount: subjects.reduce(0) { $0 + $1.measurements.count },
                    subjectCount: subjects.count,
                    reason: .repeatabilitySubjectRequiresTwoMeasurements
                )
            }
            guard subjects.allSatisfy({ series in
                series.measurements.allSatisfy(\.isFinite)
            }) else {
                return invalidRepeatability(
                    method: .pooledWithinSubjectStandardDeviation,
                    sampleCount: subjects.reduce(0) { $0 + $1.measurements.count },
                    subjectCount: subjects.count,
                    reason: .nonFiniteRepeatabilityValue
                )
            }

            let totalSampleCount = subjects.reduce(0) { $0 + $1.measurements.count }
            let degreesOfFreedom = totalSampleCount - subjects.count
            let withinSubjectSumOfSquares = subjects.reduce(0.0) { total, series in
                let mean = series.measurements.reduce(0, +) / Double(series.measurements.count)
                return total + series.measurements.reduce(0) { partial, value in
                    let deviation = value - mean
                    return partial + deviation * deviation
                }
            }
            let sem = (withinSubjectSumOfSquares / Double(degreesOfFreedom)).squareRoot()
            guard sem.isFinite else {
                return invalidRepeatability(
                    method: .pooledWithinSubjectStandardDeviation,
                    sampleCount: totalSampleCount,
                    subjectCount: subjects.count,
                    degreesOfFreedom: degreesOfFreedom,
                    reason: .numericOverflow
                )
            }
            return availableRepeatability(
                method: .pooledWithinSubjectStandardDeviation,
                sem: sem,
                sampleCount: totalSampleCount,
                subjectCount: subjects.count,
                degreesOfFreedom: degreesOfFreedom
            )
        }
    }

    private static func availableScalar(
        value: Double,
        actual: Int
    ) -> BodyScalarValidationStatistic {
        BodyScalarValidationStatistic(
            state: .available,
            value: value,
            reason: nil,
            requiredSampleCount: nil,
            actualSampleCount: actual
        )
    }

    private static func unavailableScalar(
        state: BodyValidationStatisticState,
        reason: BodyValidationStatisticReason,
        required: Int?,
        actual: Int
    ) -> BodyScalarValidationStatistic {
        BodyScalarValidationStatistic(
            state: state,
            value: nil,
            reason: reason,
            requiredSampleCount: required,
            actualSampleCount: actual
        )
    }

    private static func unavailableBlandAltman(
        state: BodyValidationStatisticState = .insufficientData,
        reason: BodyValidationStatisticReason,
        actual: Int
    ) -> BodyBlandAltman95Statistics {
        BodyBlandAltman95Statistics(
            state: state,
            bias: nil,
            sampleStandardDeviation: nil,
            lowerLimit: nil,
            upperLimit: nil,
            reason: reason,
            requiredSampleCount: 2,
            actualSampleCount: actual
        )
    }

    private static func invalidAgreementResult(
        sampleCount: Int,
        reason: BodyValidationStatisticReason,
        repeatability: BodyRepeatabilityStatistics
    ) -> BodyValidationStatisticsResult {
        let invalid = unavailableScalar(
            state: .invalidInput,
            reason: reason,
            required: nil,
            actual: sampleCount
        )
        return BodyValidationStatisticsResult(
            sampleCount: sampleCount,
            meanAbsoluteError: invalid,
            rootMeanSquareError: invalid,
            bias: invalid,
            differenceSampleStandardDeviation: invalid,
            blandAltman95: unavailableBlandAltman(
                state: .invalidInput,
                reason: reason,
                actual: sampleCount
            ),
            repeatability: repeatability
        )
    }

    private static func availableRepeatability(
        method: BodyRepeatabilityMethod,
        sem: Double,
        sampleCount: Int,
        subjectCount: Int?,
        degreesOfFreedom: Int
    ) -> BodyRepeatabilityStatistics {
        let mdc95 = mdc95Multiplier * sem
        guard sem.isFinite, mdc95.isFinite else {
            return invalidRepeatability(
                method: method,
                sampleCount: sampleCount,
                subjectCount: subjectCount,
                degreesOfFreedom: degreesOfFreedom,
                reason: .numericOverflow
            )
        }
        return BodyRepeatabilityStatistics(
            state: .available,
            method: method,
            standardErrorOfMeasurement: sem,
            minimumDetectableChange95: mdc95,
            inputSampleCount: sampleCount,
            subjectCount: subjectCount,
            degreesOfFreedom: degreesOfFreedom,
            reason: nil
        )
    }

    private static func invalidRepeatability(
        method: BodyRepeatabilityMethod,
        sampleCount: Int,
        subjectCount: Int? = nil,
        degreesOfFreedom: Int? = nil,
        reason: BodyValidationStatisticReason
    ) -> BodyRepeatabilityStatistics {
        BodyRepeatabilityStatistics(
            state: .invalidInput,
            method: method,
            standardErrorOfMeasurement: nil,
            minimumDetectableChange95: nil,
            inputSampleCount: sampleCount,
            subjectCount: subjectCount,
            degreesOfFreedom: degreesOfFreedom,
            reason: reason
        )
    }
}
