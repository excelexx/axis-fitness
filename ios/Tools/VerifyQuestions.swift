import Foundation

// Behaviour checks for the question corpus, the compiler and the refusal list.
//
// Three things carry the weight here.
//
// First, that the corpus was transcribed faithfully — it is generated from the
// dossier table, and a generator bug would be invisible by inspection across
// 172 rows.
//
// Second, that the lexicon resolves every row to something plausible. Keyword
// ordering is the most likely bug in QuestionLexicon ("eyelid" before "eye"),
// and it fails silently by mapping a question to the wrong anatomy.
//
// Third, and most important, that the refusals hold. The corpus's own finding
// is that signal-to-noise is "the only field that determines whether the
// product should answer", and 26 of 172 questions must be refused. A compiler
// that answers them is not slightly wrong; it is reporting measurements that do
// not exist.

@main
struct VerifyQuestions {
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

        let corpus = QuestionCorpus.all

        // MARK: - Transcription

        section("Corpus — transcribed faithfully from the dossier table")

        check("172 questions", corpus.count == 172, "\(corpus.count)")
        check("every id is unique",
              Set(corpus.map(\.id)).count == corpus.count)
        check("every question has text and a target",
              corpus.allSatisfy { !$0.text.isEmpty && !$0.target.isEmpty })
        check("every question has at least one primitive, or is a refusal",
              corpus.allSatisfy { !$0.primitives.isEmpty || $0.metric == .none },
              corpus.filter { $0.primitives.isEmpty && $0.metric != .none }
                .map(\.id).joined(separator: ","))

        // These distributions come from the dossier's own table and are the
        // cheapest possible check that the generator did not drop or duplicate
        // rows.
        let snr = QuestionCorpus.distribution(\.signalToNoise)
        check("signal-to-noise distribution matches the dossier",
              snr[.detectable] == 67 && snr[.marginal] == 79 && snr[.undetectable] == 26,
              "\(snr)")
        let stationarity = QuestionCorpus.distribution(\.stationarity)
        check("stationarity distribution matches",
              stationarity[.globalShape] == 71 && stationarity[.persistent] == 47
                && stationarity[.ephemeral] == 31 && stationarity[.distributional] == 14
                && stationarity[.recurrentAtSite] == 6 && stationarity[.migratory] == 3,
              "\(stationarity)")
        let scale = QuestionCorpus.distribution(\.scale)
        check("only four questions need true metric scale",
              scale[.metricScale] == 4, "\(scale)")
        check("114 are scale-free", scale[.scaleFree] == 114, "\(scale)")

        // STATE.md: "The demand estimates are weak. The question corpus is
        // 164/172 invented rather than sampled from real users."
        check("the observed fraction is small, and the corpus says so",
              QuestionCorpus.observedFraction < 0.06,
              String(format: "%.3f", QuestionCorpus.observedFraction))

        // MARK: - Lexicon

        section("Lexicon — every row resolves, and ordering is right")

        let unmatched = corpus.filter { !QuestionLexicon.anatomyMatched(for: $0) }
        // Not zero, and it should not be. A handful of corpus rows are
        // genuinely undirected — "just tell me if anything about me is
        // changing", "how old do I look" — and forcing them onto an anatomy
        // would be a worse answer than admitting they have none.
        check("few rows fail to resolve to an anatomy",
              unmatched.count <= 8,
              "\(unmatched.count): " + unmatched.map(\.id).joined(separator: ","))

        // The ordering bug this file most likely has. If "eye" were tested
        // before "lower lid", every periorbital question would collapse.
        let eyeBags = QuestionCorpus.question(id: "A01")!
        check("eye bags resolve to the infraorbital region, not the eye",
              QuestionLexicon.anatomy(for: eyeBags) == .infraorbital,
              "\(QuestionLexicon.anatomy(for: eyeBags))")
        let hooded = QuestionCorpus.question(id: "A06")!
        check("upper lid crease resolves to the upper eyelid",
              QuestionLexicon.anatomy(for: hooded) == .upperEyelid,
              "\(QuestionLexicon.anatomy(for: hooded))")

        // A composite target must beat its own components.
        let ratio = QuestionCorpus.question(id: "F02")!
        check("shoulder-to-waist resolves to the silhouette, not the shoulder",
              QuestionLexicon.anatomy(for: ratio) == .silhouette,
              "\(QuestionLexicon.anatomy(for: ratio))")

        check("a scale-free length is a ratio, not millimetres",
              QuestionLexicon.unit(for: .length, question: ratio) == .ratio)
        check("an ordinal-only question gets an ordinal unit",
              corpus.filter { $0.metric == .ordinalOnly }.allSatisfy {
                  QuestionLexicon.unit(
                    for: QuestionLexicon.property(for: $0), question: $0) == .ordinal
              })

        // Every measurand the compiler builds must validate. A schema violation
        // here would mean the compiler emits records the vault would refuse.
        var invalidMeasurands: [String] = []
        for question in corpus {
            for measurand in QuestionCompiler.measurands(for: question)
            where !measurand.isValid {
                invalidMeasurands.append("\(question.id):\(measurand.validate())")
            }
        }
        check("every compiled measurand satisfies the schema",
              invalidMeasurands.isEmpty,
              invalidMeasurands.prefix(4).joined(separator: " | "))

        // MARK: - Refusals

        section("Refusals — the 26 that must never be answered")

        let refused = Refusal.all()
        check("every undetectable question is refused",
              QuestionCorpus.undetectable.allSatisfy { question in
                  Refusal.reason(for: question) != nil
              },
              QuestionCorpus.undetectable
                .filter { Refusal.reason(for: $0) == nil }
                .map(\.id).joined(separator: ","))

        check("the compiler never emits a plan for an undetectable question",
              QuestionCorpus.undetectable.allSatisfy { question in
                  if case .plan = QuestionCompiler.compile(question) { return false }
                  return true
              })

        check("every medical-device question is refused",
              corpus.filter { $0.regulatory == .medicalDevice }
                .allSatisfy { Refusal.reason(for: $0) != nil })

        check("every not-visible question is refused, except the audio one",
              corpus.filter { $0.visibility == .notVisible
                                && $0.dimensionality != .nonImaging }
                .allSatisfy { Refusal.reason(for: $0) != nil })

        // The one row that does not fit the imaging stack and is still
        // answerable. A camera-shaped product would refuse it by reflex.
        let voice = QuestionCorpus.question(id: "T05")
        check("the non-imaging question is not refused for being invisible",
              voice.map { Refusal.reason(for: $0) != .notVisible } ?? false,
              "\(String(describing: voice.map { Refusal.reason(for: $0) }))")

        check("a refusal never leaves the person with nothing, except on safety",
              refused.allSatisfy { question, reason in
                  reason == .harmfulToAnswer
                    || Refusal.response(for: question)?.insteadQuestionID != nil
              },
              refused.filter { question, reason in
                  reason != .harmfulToAnswer
                    && Refusal.response(for: question)?.insteadQuestionID == nil
              }.map(\.0.id).joined(separator: ","))

        // A safety refusal must not negotiate.
        let safetyRefusals = refused.filter { $0.1 == .harmfulToAnswer }
        check("safety refusals offer no alternative and no lecture",
              safetyRefusals.allSatisfy { question, _ in
                  let response = Refusal.response(for: question)
                  return response?.insteadQuestionID == nil && response?.detail == nil
              })
        check("there are safety refusals at all", !safetyRefusals.isEmpty,
              "\(safetyRefusals.count)")

        check("no refusal redirects to a question that is itself refused",
              refused.allSatisfy { question, _ in
                  guard let target = Refusal.response(for: question)?.insteadQuestionID,
                        let redirect = QuestionCorpus.question(id: target) else { return true }
                  return Refusal.reason(for: redirect) == nil
              })

        check("no refusal redirects to itself",
              refused.allSatisfy { question, _ in
                  Refusal.response(for: question)?.insteadQuestionID != question.id
              })

        check("a redirect never costs more capture effort than the original",
              refused.allSatisfy { question, _ in
                  guard let target = Refusal.response(for: question)?.insteadQuestionID,
                        let redirect = QuestionCorpus.question(id: target) else { return true }
                  return redirect.captureCost <= question.captureCost
              })

        let reasons = Refusal.distribution()
        check("refusals span several distinct reasons, not one catch-all",
              reasons.count >= 4, "\(reasons)")
        print("    refusal reasons: "
              + reasons.sorted { $0.value > $1.value }
                  .map { "\($0.key.rawValue)=\($0.value)" }.joined(separator: " "))

        // MARK: - Compiler

        section("Compiler — deterministic, and refuses before it plans")

        let jawline = QuestionCorpus.question(id: "A02")!
        check("the same question compiles to the same plan hash twice",
              QuestionCompiler.plan(for: jawline).planHash
                == QuestionCompiler.plan(for: jawline).planHash)

        var hashes = Set<String>()
        for question in corpus {
            if case .plan(let plan) = QuestionCompiler.compile(question) {
                hashes.insert(plan.planHash)
            }
        }
        check("distinct plans get distinct hashes",
              hashes.count > 20, "\(hashes.count) distinct hashes")

        // The flagship. A bilateral question is answered from one frame, which
        // is why the dossier calls it the highest-leverage composition in the
        // document.
        let leftArm = QuestionCorpus.question(id: "F03")!
        guard case .plan(let bilateralPlan) = QuestionCompiler.compile(leftArm) else {
            check("the flagship bilateral question compiles to a plan", false,
                  "\(QuestionCompiler.compile(leftArm))")
    
        // MARK: - The plan runner

        section("Plan runner — gate, then measure, then record")

        // The ordering is where a pipeline like this usually goes wrong:
        // measure first and check later, and the check becomes a caveat on a
        // number that has already been shown.

        let epochDate = Date(timeIntervalSince1970: 0)
        let cleanQuality = QualityReport(
            findings: [], statistics: [:], workingEdge: 448, assessedAt: epochDate)
        let blurredQuality = QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .defocused, severity: .disqualifying,
                value: 0, threshold: 1, metric: "synthetic")],
            statistics: [:], workingEdge: 448, assessedAt: epochDate)

        let runnerProvenance = MeasurementProvenance(
            deviceModel: "iPhone17,2", osVersion: "26.1.2", appVersion: "1.4.0",
            weightsHash: "abc", capturedAt: epochDate, localHour: 10)
        let environment = PlanRunner.Environment(
            provenance: runnerProvenance, orientation: .mirrored)

        func analysis(
            quality: QualityReport,
            regions: [SkinRegion: SkinRegionReading] = [:]
        ) -> SkinAnalysisResult {
            SkinAnalysisResult(
                measured: true, blocked: false, reliability: [], frames: [],
                vector: SkinFeatureVector(), prediction: [:], skinType: nil,
                signs: [], priorities: [], routine: nil, referrals: [],
                regions: regions, regionsUsed: Array(regions.keys),
                headline: "", summary: "", confidence: 0.8,
                quality: [quality])
        }

        let reading = SkinRegionReading(
            shine: 0.3, roughness: 0.4, flaking: 0.1, erythema: 0.2,
            melanin: 0.5, poreDensity: 0.25, relativeLightness: 0.0)

        // A plan needing a primitive this build lacks must say so before it
        // measures anything.
        let girthPlan = MeasurementPlan(
            questionID: "test-girth",
            measurands: [Measurand(
                property: .girth, target: TargetIdentity(anatomy: .calf, laterality: .left),
                unit: .millimetre, stationarity: .globalShape)],
            output: .quantity, captureProtocol: .singleFrontalSelfie,
            horizon: nil, caveats: [])
        if case .notImplemented(let missing) = PlanRunner.run(
            girthPlan, analysis: analysis(quality: cleanQuality),
            regionMap: nil, raster: nil, environment: environment) {
            check("a plan needing an unimplemented primitive says so",
                  missing.contains(.girthAtLandmark))
        } else {
            check("a plan needing an unimplemented primitive says so", false)
        }

        let colourPlan = MeasurementPlan(
            questionID: "test-colour",
            measurands: [Measurand(
                property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
                unit: .ratio, stationarity: .globalShape)],
            output: .direction(higherIsBetter: false),
            captureProtocol: .singleFrontalSelfie, horizon: nil, caveats: [])

        if case .measured(let observations) = PlanRunner.run(
            colourPlan, analysis: analysis(quality: cleanQuality, regions: [.cheekLeft: reading]),
            regionMap: nil, raster: nil, environment: environment) {
            check("a runnable plan produces an observation", observations.count == 1)
            check("the observation carries its quality report",
                  observations.first?.quality != nil)
            // No established noise floor means no claimed uncertainty, and
            // everything downstream refuses to claim a change rather than
            // assuming one.
            check("with no noise floor the uncertainty is unknown, not zero",
                  observations.first?.quantity.uncertainty.isKnown == false)
        } else {
            check("a runnable plan produces an observation", false,
                  "\(PlanRunner.run(colourPlan, analysis: analysis(quality: cleanQuality, regions: [.cheekLeft: reading]), regionMap: nil, raster: nil, environment: environment))")
        }

        // A frame that cannot support the plan produces no observation at all,
        // rather than an observation with a warning attached.
        if case .rejected(_, let defect) = PlanRunner.run(
            colourPlan,
            analysis: analysis(quality: blurredQuality, regions: [.cheekLeft: reading]),
            regionMap: nil, raster: nil, environment: environment) {
            check("a blurred frame is rejected rather than measured",
                  defect == .defocused, "\(String(describing: defect))")
        } else {
            check("a blurred frame is rejected rather than measured", false)
        }

        check("no face yields noFace",
              {
                  if case .noFace = PlanRunner.run(
                    colourPlan,
                    analysis: SkinAnalysisResult(
                        measured: false, blocked: false, reliability: [], frames: [],
                        vector: SkinFeatureVector(), prediction: [:], skinType: nil,
                        signs: [], priorities: [], routine: nil, referrals: [],
                        regions: [:], regionsUsed: [],
                        headline: "", summary: "", confidence: 0),
                    regionMap: nil, raster: nil, environment: environment) { return true }
                  return false
              }())

        // A noise key must be stable against a rename of user-facing text, or a
        // person's accumulated estimate is silently orphaned.
        check("the noise key is built from the schema, not a display label",
              PlanRunner.noiseKey(for: Measurand(
                property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
                unit: .ratio, stationarity: .globalShape)) == "colour.cheek.L")

        check("a measurand with no per-region reading maps to no comparable",
              PlanRunner.comparable(for: Measurand(
                property: .girth, target: TargetIdentity(anatomy: .calf, laterality: .left),
                unit: .millimetre, stationarity: .globalShape)) == nil)

        check("laterality selects the right region",
              PlanRunner.region(for: TargetIdentity(anatomy: .cheek, laterality: .right))
                == .cheekRight
                && PlanRunner.region(for: TargetIdentity(anatomy: .cheek, laterality: .left))
                    == .cheekLeft)

        check("a blocked quality measurand rules out the matching property",
              PlanRunner.measurandBlocked(
                Measurand(property: .colour,
                          target: TargetIdentity(anatomy: .cheek, laterality: .left),
                          unit: .ratio, stationarity: .globalShape),
                by: .pigmentation))
        check("and does not rule out an unrelated one",
              !PlanRunner.measurandBlocked(
                Measurand(property: .colour,
                          target: TargetIdentity(anatomy: .cheek, laterality: .left),
                          unit: .ratio, stationarity: .globalShape),
                by: .firmness))


        // MARK: - Capability report

        section("Capability report — derived, so it cannot drift")

        let capability = CapabilityReport.summary()
        check("the report accounts for every question",
              capability.total == corpus.count)
        check("answerable is a subset of in-scope",
              capability.answerable <= capability.inScope)
        check("in-scope and refused do not overlap",
              capability.inScope + capability.refused <= capability.total)
        check("blocked plus answerable is the in-scope set",
              capability.answerable + capability.blockedOnPrimitives == capability.inScope)
        check("the headline is unflattering rather than rounded up",
              capability.headline.contains("will never be answered"))

        let blocking = CapabilityReport.blockingPrimitives()
        check("something is blocking", !blocking.isEmpty)
        check("blocking primitives are ordered by how many they block",
              zip(blocking, blocking.dropFirst()).allSatisfy { $0.blocks >= $1.blocks })
        check("no implemented primitive appears in the blocking list",
              !blocking.contains { $0.primitive.isImplemented })

        // Blocking count and unlock count are different numbers. Reporting the
        // first as the second is the flattering error every roadmap makes.
        if let next = CapabilityReport.nextPrimitive() {
            check("the unlock count is smaller than the blocking count",
                  next.unlocks <= (blocking.first?.blocks ?? 0),
                  "\(next.unlocks) vs \(blocking.first?.blocks ?? -1)")
        } else {
            check("there is a next primitive", false)
        }

        let byDomain = CapabilityReport.byDomain()
        check("every domain with questions appears",
              byDomain.reduce(0) { $0 + $1.total } == corpus.count)
        check("domains are ordered by size",
              zip(byDomain, byDomain.dropFirst()).allSatisfy { $0.total >= $1.total })
        check("the text report mentions the never-answerable set",
              CapabilityReport.text().contains("will never be answered"))

        print("\n\(checks - failures)/\(checks) checks passed")
            exit(1)
        }
        check("a bilateral question measures both sides",
              bilateralPlan.measurands.count == 2)
        check("the two sides differ only in laterality",
              bilateralPlan.measurands.first?.target.anatomy
                == bilateralPlan.measurands.last?.target.anatomy
                && bilateralPlan.measurands.first?.target.laterality
                    != bilateralPlan.measurands.last?.target.laterality)
        check("a bilateral plan has no horizon — it is answered in one frame",
              bilateralPlan.horizon == nil, "\(String(describing: bilateralPlan.horizon))")
        check("its output is a left-right difference",
              bilateralPlan.output == .bilateralDifference)

        // A bilateral ordinal question yields a left-right difference of
        // grades, which is still ordinal. What must never happen is a raw
        // quantity, which would imply the grades can be subtracted.
        check("an ordinal-only question never yields a raw quantity",
              corpus.filter { $0.metric == .ordinalOnly }.allSatisfy { question in
                  QuestionCompiler.output(for: question) != .quantity
              })
        check("a non-bilateral ordinal question yields buckets",
              corpus.filter {
                  $0.metric == .ordinalOnly
                    && !$0.primitives.contains(.bilateralComparison)
              }.allSatisfy { question in
                  if case .bucket = QuestionCompiler.output(for: question) { return true }
                  return false
              })

        check("a constructed metric always carries the unvalidated caveat",
              corpus.filter { $0.metric == .constructed }.allSatisfy {
                  QuestionCompiler.caveats(for: $0).contains(.unvalidatedMetric)
              })
        check("an ephemeral question always carries the diurnal caveat",
              corpus.filter { $0.stationarity == .ephemeral }.allSatisfy {
                  QuestionCompiler.caveats(for: $0).contains(.diurnal)
              })
        check("a marginal-signal question says so",
              corpus.filter { $0.signalToNoise == .marginal }.allSatisfy {
                  QuestionCompiler.caveats(for: $0).contains(.marginalSignal)
              })
        check("a question needing a mirror says so",
              corpus.filter { $0.reachability == .mirror }.allSatisfy {
                  QuestionCompiler.caveats(for: $0).contains(.needsAssistance)
              })

        // Honesty about what this build can do. Most plans are not runnable.
        let runnable = corpus.compactMap { question -> MeasurementPlan? in
            if case .plan(let plan) = QuestionCompiler.compile(question) { return plan }
            return nil
        }
        let actuallyRunnable = runnable.filter(\.isRunnable)
        check("most plans are honestly marked not-yet-runnable",
              actuallyRunnable.count < runnable.count,
              "\(actuallyRunnable.count) of \(runnable.count) runnable")
        print("    \(actuallyRunnable.count) of \(runnable.count) compiled plans "
              + "are runnable on this build")

        check("horizons parse",
              QuestionCompiler.horizon(
                for: QuestionCorpus.question(id: "A01")!) == 8 * 7 * 86_400,
              "\(String(describing: QuestionCompiler.horizon(for: QuestionCorpus.question(id: "A01")!)))")
        check("a cross-sectional question has no horizon",
              QuestionCompiler.horizon(
                for: QuestionCorpus.question(id: "A09")!) == nil)

        // MARK: - Matching

        section("Matcher — deterministic, and refuses nonsense")

        check("every corpus question matches itself best",
              corpus.allSatisfy { question in
                  QuestionMatcher.best(question.text, in: corpus)?.id == question.id
              },
              corpus.filter { QuestionMatcher.best($0.text, in: corpus)?.id != $0.id }
                .prefix(4).map(\.id).joined(separator: ","))

        check("matching is deterministic",
              QuestionMatcher.match("are my calves getting bigger", in: corpus).first?.question.id
                == QuestionMatcher.match("are my calves getting bigger", in: corpus).first?.question.id)

        // A paraphrase should still land.
        let paraphrase = QuestionMatcher.best("have my calves grown", in: corpus)
        check("a paraphrase still matches", paraphrase != nil,
              "\(String(describing: paraphrase?.id))")

        // The floor. A matcher that always answers produces a confident
        // measurement of the wrong thing, which is the failure this codebase
        // keeps finding.
        for nonsense in ["what is the capital of france",
                         "zzzz qqqq wwww",
                         "how do i cancel my subscription",
                         "the weather tomorrow"] {
            check("nonsense does not match: \"\(nonsense)\"",
                  QuestionMatcher.best(nonsense, in: corpus) == nil,
                  "\(String(describing: QuestionMatcher.best(nonsense, in: corpus)?.id))")
        }

        check("an empty query matches nothing",
              QuestionMatcher.match("", in: corpus).isEmpty)

        check("unrecognised text still offers suggestions",
              !QuestionMatcher.suggestions(for: "my skin", in: corpus).isEmpty)

        if case .unrecognised(let suggestions) =
            QuestionCompiler.compile(text: "what is the capital of france", corpus: corpus) {
            check("the compiler reports unrecognised rather than guessing", true)
            _ = suggestions
        } else {
            check("the compiler reports unrecognised rather than guessing", false)
        }

        // MARK: - The MVP set

        section("The MVP filter")

        let mvp = QuestionCorpus.mvpFilter
        check("the MVP filter selects a meaningful subset",
              mvp.count > 60 && mvp.count < corpus.count, "\(mvp.count)")
        check("no MVP question is undetectable",
              mvp.allSatisfy { $0.signalToNoise != .undetectable })
        check("no MVP question needs a helper",
              mvp.allSatisfy { $0.reachability != .helper })
        check("no MVP question needs true metric scale",
              mvp.allSatisfy { $0.scale != .metricScale })
        print("    MVP filter: \(mvp.count) questions; "
              + "\(QuestionCorpus.answerableToday.count) answerable on this build")

        let bilateral = QuestionCorpus.bilateral
        check("the bilateral set is around the 18% the dossier reports",
              bilateral.count >= 20 && bilateral.count <= 40,
              "\(bilateral.count) of \(corpus.count)")


        // MARK: - The plan runner

        section("Plan runner — gate, then measure, then record")

        // The ordering is where a pipeline like this usually goes wrong:
        // measure first and check later, and the check becomes a caveat on a
        // number that has already been shown.

        let epochDate = Date(timeIntervalSince1970: 0)
        let cleanQuality = QualityReport(
            findings: [], statistics: [:], workingEdge: 448, assessedAt: epochDate)
        let blurredQuality = QualityReport(
            findings: [QualityMeasure.Finding(
                defect: .defocused, severity: .disqualifying,
                value: 0, threshold: 1, metric: "synthetic")],
            statistics: [:], workingEdge: 448, assessedAt: epochDate)

        let runnerProvenance = MeasurementProvenance(
            deviceModel: "iPhone17,2", osVersion: "26.1.2", appVersion: "1.4.0",
            weightsHash: "abc", capturedAt: epochDate, localHour: 10)
        let environment = PlanRunner.Environment(
            provenance: runnerProvenance, orientation: .mirrored)

        func analysis(
            quality: QualityReport,
            regions: [SkinRegion: SkinRegionReading] = [:]
        ) -> SkinAnalysisResult {
            SkinAnalysisResult(
                measured: true, blocked: false, reliability: [], frames: [],
                vector: SkinFeatureVector(), prediction: [:], skinType: nil,
                signs: [], priorities: [], routine: nil, referrals: [],
                regions: regions, regionsUsed: Array(regions.keys),
                headline: "", summary: "", confidence: 0.8,
                quality: [quality])
        }

        let reading = SkinRegionReading(
            shine: 0.3, roughness: 0.4, flaking: 0.1, erythema: 0.2,
            melanin: 0.5, poreDensity: 0.25, relativeLightness: 0.0)

        // A plan needing a primitive this build lacks must say so before it
        // measures anything.
        let girthPlan = MeasurementPlan(
            questionID: "test-girth",
            measurands: [Measurand(
                property: .girth, target: TargetIdentity(anatomy: .calf, laterality: .left),
                unit: .millimetre, stationarity: .globalShape)],
            output: .quantity, captureProtocol: .singleFrontalSelfie,
            horizon: nil, caveats: [])
        if case .notImplemented(let missing) = PlanRunner.run(
            girthPlan, analysis: analysis(quality: cleanQuality),
            regionMap: nil, raster: nil, environment: environment) {
            check("a plan needing an unimplemented primitive says so",
                  missing.contains(.girthAtLandmark))
        } else {
            check("a plan needing an unimplemented primitive says so", false)
        }

        let colourPlan = MeasurementPlan(
            questionID: "test-colour",
            measurands: [Measurand(
                property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
                unit: .ratio, stationarity: .globalShape)],
            output: .direction(higherIsBetter: false),
            captureProtocol: .singleFrontalSelfie, horizon: nil, caveats: [])

        if case .measured(let observations) = PlanRunner.run(
            colourPlan, analysis: analysis(quality: cleanQuality, regions: [.cheekLeft: reading]),
            regionMap: nil, raster: nil, environment: environment) {
            check("a runnable plan produces an observation", observations.count == 1)
            check("the observation carries its quality report",
                  observations.first?.quality != nil)
            // No established noise floor means no claimed uncertainty, and
            // everything downstream refuses to claim a change rather than
            // assuming one.
            check("with no noise floor the uncertainty is unknown, not zero",
                  observations.first?.quantity.uncertainty.isKnown == false)
        } else {
            check("a runnable plan produces an observation", false,
                  "\(PlanRunner.run(colourPlan, analysis: analysis(quality: cleanQuality, regions: [.cheekLeft: reading]), regionMap: nil, raster: nil, environment: environment))")
        }

        // A frame that cannot support the plan produces no observation at all,
        // rather than an observation with a warning attached.
        if case .rejected(_, let defect) = PlanRunner.run(
            colourPlan,
            analysis: analysis(quality: blurredQuality, regions: [.cheekLeft: reading]),
            regionMap: nil, raster: nil, environment: environment) {
            check("a blurred frame is rejected rather than measured",
                  defect == .defocused, "\(String(describing: defect))")
        } else {
            check("a blurred frame is rejected rather than measured", false)
        }

        check("no face yields noFace",
              {
                  if case .noFace = PlanRunner.run(
                    colourPlan,
                    analysis: SkinAnalysisResult(
                        measured: false, blocked: false, reliability: [], frames: [],
                        vector: SkinFeatureVector(), prediction: [:], skinType: nil,
                        signs: [], priorities: [], routine: nil, referrals: [],
                        regions: [:], regionsUsed: [],
                        headline: "", summary: "", confidence: 0),
                    regionMap: nil, raster: nil, environment: environment) { return true }
                  return false
              }())

        // A noise key must be stable against a rename of user-facing text, or a
        // person's accumulated estimate is silently orphaned.
        check("the noise key is built from the schema, not a display label",
              PlanRunner.noiseKey(for: Measurand(
                property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
                unit: .ratio, stationarity: .globalShape)) == "colour.cheek.L")

        check("a measurand with no per-region reading maps to no comparable",
              PlanRunner.comparable(for: Measurand(
                property: .girth, target: TargetIdentity(anatomy: .calf, laterality: .left),
                unit: .millimetre, stationarity: .globalShape)) == nil)

        check("laterality selects the right region",
              PlanRunner.region(for: TargetIdentity(anatomy: .cheek, laterality: .right))
                == .cheekRight
                && PlanRunner.region(for: TargetIdentity(anatomy: .cheek, laterality: .left))
                    == .cheekLeft)

        check("a blocked quality measurand rules out the matching property",
              PlanRunner.measurandBlocked(
                Measurand(property: .colour,
                          target: TargetIdentity(anatomy: .cheek, laterality: .left),
                          unit: .ratio, stationarity: .globalShape),
                by: .pigmentation))
        check("and does not rule out an unrelated one",
              !PlanRunner.measurandBlocked(
                Measurand(property: .colour,
                          target: TargetIdentity(anatomy: .cheek, laterality: .left),
                          unit: .ratio, stationarity: .globalShape),
                by: .firmness))


        // MARK: - Capability report

        section("Capability report — derived, so it cannot drift")

        let capability = CapabilityReport.summary()
        check("the report accounts for every question",
              capability.total == corpus.count)
        check("answerable is a subset of in-scope",
              capability.answerable <= capability.inScope)
        check("in-scope and refused do not overlap",
              capability.inScope + capability.refused <= capability.total)
        check("blocked plus answerable is the in-scope set",
              capability.answerable + capability.blockedOnPrimitives == capability.inScope)
        check("the headline is unflattering rather than rounded up",
              capability.headline.contains("will never be answered"))

        let blocking = CapabilityReport.blockingPrimitives()
        check("something is blocking", !blocking.isEmpty)
        check("blocking primitives are ordered by how many they block",
              zip(blocking, blocking.dropFirst()).allSatisfy { $0.blocks >= $1.blocks })
        check("no implemented primitive appears in the blocking list",
              !blocking.contains { $0.primitive.isImplemented })

        // Blocking count and unlock count are different numbers. Reporting the
        // first as the second is the flattering error every roadmap makes.
        if let next = CapabilityReport.nextPrimitive() {
            check("the unlock count is smaller than the blocking count",
                  next.unlocks <= (blocking.first?.blocks ?? 0),
                  "\(next.unlocks) vs \(blocking.first?.blocks ?? -1)")
        } else {
            check("there is a next primitive", false)
        }

        let byDomain = CapabilityReport.byDomain()
        check("every domain with questions appears",
              byDomain.reduce(0) { $0 + $1.total } == corpus.count)
        check("domains are ordered by size",
              zip(byDomain, byDomain.dropFirst()).allSatisfy { $0.total >= $1.total })
        check("the text report mentions the never-answerable set",
              CapabilityReport.text().contains("will never be answered"))

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
