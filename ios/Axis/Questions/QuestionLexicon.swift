import Foundation

/// The mapping from a corpus question's prose to the schema.
///
/// ## Why this is a table and not inference
///
/// The corpus records a question's `target` as free text — "infraorbital hollow
/// + lower lid contour", "biacromial/waist widths". Something has to turn that
/// into a `TargetIdentity.Anatomy` and a `Measurand.Property`, and there are
/// exactly two ways: match on words, or ask a model.
///
/// `MEASUREMENT_COMPILER.md` rules out the second for anything in the execution
/// path — a plan that varies between re-asks produces a metric that changes for
/// reasons unrelated to the body. So: words.
///
/// The keyword lists below are ordered, and **order is significant**. "lower
/// eyelid" must be tested before "eyelid" and "eyelid" before "eye", or every
/// periorbital question collapses to the same anatomy. That is the single most
/// likely bug in this file, and `VerifyQuestions` checks every corpus row
/// resolves to something plausible rather than trusting the ordering by
/// inspection.
///
/// ## Honest limits
///
/// This resolves the 172 rows that exist. It is not a general parser and will
/// map an unfamiliar target phrase to the closest keyword it happens to
/// contain, which for a new corpus row could be wrong. New rows should be
/// checked against `VerifyQuestions`, which is why that harness asserts
/// coverage rather than sampling it.
enum QuestionLexicon {

    /// Anatomy keywords, most specific first.
    ///
    /// Longest-match-wins would be the tidier rule, but it is wrong here:
    /// "shoulder-to-waist" contains both "shoulder" and "waist" and the
    /// question is about the ratio, whose anatomy is the silhouette. Explicit
    /// ordering lets that be stated.
    static let anatomyKeywords: [(String, TargetIdentity.Anatomy)] = [
        // Composite or ratio targets, which must beat their own components.
        ("shoulder-to-waist", .silhouette),
        ("biacromial", .silhouette),
        ("waist-to-hip", .silhouette),
        ("whole physique", .silhouette),
        ("global appearance", .wholeBody),
        ("silhouette", .silhouette),
        ("physique", .silhouette),

        // Periorbital, most specific first.
        ("infraorbital", .infraorbital),
        ("lower lid", .lowerEyelid),
        ("upper lid", .upperEyelid),
        ("eyelid", .upperEyelid),
        ("periorbital", .infraorbital),
        ("under-eye", .infraorbital),
        ("eye bag", .infraorbital),
        ("crow", .crowsFeet),
        ("canthal", .infraorbital),
        ("intercanthal", .infraorbital),
        ("brow", .eyebrow),
        ("lash", .upperEyelid),

        // Face.
        ("nasolabial", .nasolabial),
        ("nasal", .nose),
        ("nose", .nose),
        ("malar", .malar),
        ("cheekbone", .malar),
        ("cheek", .cheek),
        ("mandibular", .jawline),
        ("jawline", .jawline),
        ("jaw", .jawline),
        ("submental", .submental),
        ("double chin", .submental),
        ("chin", .chin),
        ("vermilion", .lip),
        ("lip", .lip),
        ("perioral", .perioral),
        ("midface", .wholeFace),
        ("forehead", .forehead),
        ("glabella", .glabella),
        ("temple", .temple),
        ("facial", .wholeFace),
        ("face", .wholeFace),
        ("ear", .ear),

        // Hair.
        ("scalp", .scalpVertex),
        ("vertex", .scalpVertex),
        ("crown", .scalpVertex),
        ("hairline", .hairline),
        ("recession", .templeRecession),
        ("beard", .beard),
        ("hair", .scalpVertex),

        // Torso.
        ("abdominal", .abdomen),
        ("abdomen", .abdomen),
        ("waist", .waist),
        ("chest", .chest),
        ("gyneco", .chest),
        ("neck-shoulder", .trap),
        ("trap", .trap),
        ("lat", .lat),
        ("shoulder", .shoulder),
        ("neck", .neck),
        ("back", .back),
        ("torso", .silhouette),

        // Limbs.
        ("deltoid", .shoulder),
        ("upper arm", .upperArm),
        ("forearm", .forearm),
        ("arm", .upperArm),
        ("wrist", .wrist),
        ("nail", .nail),
        ("hand", .hand),
        ("finger", .hand),
        ("gluteal", .glute),
        ("glute", .glute),
        ("hip", .hip),
        ("thigh", .thigh),
        ("knee", .knee),
        ("calf", .calf),
        ("ankle", .ankle),
        ("foot", .foot),
        ("feet", .foot),
        ("leg", .thigh),

        // Sites the clinical and non-aesthetic domains name. Added after
        // VerifyQuestions found 73 of 172 rows falling back to `wholeBody` --
        // the aesthetic and fitness vocabulary alone covers less than half the
        // corpus, and a row that falls back is a row silently missing from
        // every anatomy-filtered list.
        ("achilles", .achilles),
        ("tendon", .achilles),
        ("mcp", .knuckle),
        ("pip", .knuckle),
        ("knuckle", .knuckle),
        ("digit", .digit),
        ("elbow", .elbow),
        ("infrasternal", .ribcage),
        ("rib", .ribcage),
        ("thoracic", .ribcage),
        ("asis", .pelvis),
        ("psis", .pelvis),
        ("pelvic", .pelvis),
        ("craniovertebral", .spine),
        ("sagittal alignment", .spine),
        ("scoliosis", .spine),
        ("trunk", .trunk),
        ("cranial", .cranium),
        ("head shape", .cranium),
        ("stature", .wholeBody),
        ("scleral", .sclera),
        ("proptosis", .palpebralFissure),
        ("palpebral", .palpebralFissure),
        ("nostril", .nostril),
        ("tooth", .tooth),
        ("teeth", .tooth),
        ("incisor", .tooth),
        ("gingival", .gingiva),
        ("gum", .gingiva),
        ("smile arc", .smile),
        ("umbilical", .umbilicus),
        ("belly button", .umbilicus),
        ("linea nigra", .abdomen),
        ("midline pigment", .abdomen),
        ("diastasis", .abdomen),
        ("inter-recti", .abdomen),
        ("breast", .breast),
        ("implant", .breast),
        ("part-line", .scalpVertex),
        ("bald patch", .scalpVertex),
        ("shed count", .scalpVertex),
        ("eczema", .elbow),
        ("driving side", .cheek),

        // Whole-person and undirected targets. These are not failures to match
        // — the question genuinely has no site — and listing them explicitly
        // keeps them out of the fallback count so the fallback count means
        // something.
        ("lean mass", .wholeBody),
        ("adiposity", .wholeBody),
        ("fat vs fluid", .wholeBody),
        ("total body water", .wholeBody),
        ("perceived age", .wholeFace),
        ("apparent age", .wholeFace),
        ("undirected", .wholeBody),
        ("cross-person", .wholeBody),
        ("second derivative", .wholeBody),
        ("speaking f0", .neck),

        // Targets that name a *feature* rather than a site. The question is
        // legitimately site-unspecified — a mole, a bruise, a plaque can be
        // anywhere, and the corpus flags most of these as needing
        // clarification. They resolve to the whole body deliberately, and are
        // listed here so `anatomyMatched` reports them as resolved rather than
        // as failures to parse. The site comes from the person at capture time.
        ("naevus", .wholeBody),
        ("macule", .wholeBody),
        ("lesion", .wholeBody),
        ("plaque", .wholeBody),
        ("nodule", .wholeBody),
        ("wheal", .wholeBody),
        ("stria", .wholeBody),
        ("bruise", .wholeBody),
        ("ecchymosis", .wholeBody),
        ("wound", .wholeBody),
        ("scar", .wholeBody),
        ("depigmented", .wholeBody),
        ("vein", .wholeBody),
        ("pore", .wholeFace),
        ("erythema", .wholeFace),
        ("ephelis", .wholeFace),
        ("freckle", .wholeFace),
        ("chromatic", .wholeFace),
        ("desquamation", .wholeBody),
        ("tewl", .wholeBody),
        ("barrier function", .wholeBody),
        ("elasticity", .wholeBody),
        ("hydration", .wholeBody),
        ("tattoo", .wholeBody),
        ("flush", .wholeFace),
        ("step symmetry", .foot),
        ("gait", .foot),
        ("girth vs", .wholeBody),
        ("cva vs", .spine),
    ]

    /// Resolve a question's target phrase to an anatomy.
    ///
    /// Falls back to `wholeBody` rather than failing, because a corpus row with
    /// an unmatched target is a row that would otherwise be silently dropped
    /// from every list. `VerifyQuestions` asserts the fallback rate stays low,
    /// which turns "this is approximate" into a measured claim.
    static func anatomy(for question: Question) -> TargetIdentity.Anatomy {
        let haystack = (question.target + " " + question.text).lowercased()
        for (keyword, anatomy) in anatomyKeywords where haystack.contains(keyword) {
            return anatomy
        }
        return .wholeBody
    }

    /// Whether the anatomy resolution actually matched, as opposed to falling
    /// back.
    static func anatomyMatched(for question: Question) -> Bool {
        let haystack = (question.target + " " + question.text).lowercased()
        return anatomyKeywords.contains { haystack.contains($0.0) }
    }

    /// Property keywords, most specific first.
    static let propertyKeywords: [(String, Measurand.Property)] = [
        ("density", .density),
        ("per unit area", .density),
        ("count", .count),
        ("number of", .count),
        ("volume", .volume),
        ("girth", .girth),
        ("circumference", .girth),
        ("thickness", .girth),
        ("ratio", .ratio),
        ("proportion", .ratio),
        ("angle", .angle),
        ("tilt", .angle),
        ("slope", .angle),
        ("area", .area),
        ("coverage", .area),
        ("contour", .contour),
        ("silhouette", .contour),
        ("shape", .contour),
        ("outline", .contour),
        ("width", .length),
        ("height", .length),
        ("length", .length),
        ("projection", .length),
        ("distance", .length),
        ("colour", .colour),
        ("color", .colour),
        ("pigment", .colour),
        ("redness", .colour),
        ("erythema", .colour),
        ("tone", .colour),
        ("shading", .texture),
        ("relief", .texture),
        ("texture", .texture),
        ("roughness", .texture),
        ("reflectance", .texture),
        ("visibility", .texture),
        ("scale", .grade),
        ("grade", .grade),
    ]

    /// Resolve a property.
    ///
    /// Falls back on the question's declared primitives rather than on a
    /// default, which is the more reliable signal: the corpus assigns
    /// primitives deliberately and the target phrase is prose.
    /// Resolve a property.
    ///
    /// An ordinal-only question is a **grade**, whatever its target phrase
    /// says. That is checked first rather than last, and the reason is a bug
    /// VerifyQuestions caught: "are my eye bags improving" has the target
    /// phrase "infraorbital hollow + lower lid contour", which matched
    /// `contour` — and a contour is expressed as a ratio, which cannot hold an
    /// ordinal grade. The schema rejected the resulting measurand.
    ///
    /// The conceptual point underneath is worth keeping: when only a
    /// photonumeric scale is defensible, you are grading rather than measuring,
    /// and the thing being graded does not change that.
    static func property(for question: Question) -> Measurand.Property {
        if question.metric == .ordinalOnly { return .grade }
        let haystack = (question.target + " " + question.text).lowercased()
        for (keyword, property) in propertyKeywords where haystack.contains(keyword) {
            return property
        }
        if question.primitives.contains(.silhouetteExtraction) { return .contour }
        if question.primitives.contains(.girthAtLandmark) { return .girth }
        if question.primitives.contains(.densityPerArea) { return .density }
        if question.primitives.contains(.blobDetection) { return .count }
        if question.primitives.contains(.regionalColour) { return .colour }
        if question.primitives.contains(.textureStatistics) { return .texture }
        if question.primitives.contains(.landmarkMorphometry) { return .ratio }
        if question.primitives.contains(.areaPlanimetry) { return .area }
        if question.primitives.contains(.volumeDifferencing) { return .volume }
        return .grade
    }

    /// The property as it will actually be recorded, after the scale class is
    /// applied.
    ///
    /// A scale-free question does not measure a length — it measures a
    /// **ratio** of lengths. VerifyQuestions found this as a schema violation:
    /// "my left arm looks smaller than my right" resolves to `girth`, is
    /// classed `SF`, and a girth cannot be expressed as a ratio because a girth
    /// is a length. The resolution is that the measurand was wrong, not the
    /// unit: what that question measures is the ratio of two girths, which
    /// needs no absolute scale, which is exactly what `SF` means.
    ///
    /// This is the single place the `SF` / `SN` / `MS` axis changes the shape
    /// of the record rather than just its units.
    static func recordedProperty(for question: Question) -> Measurand.Property {
        let base = property(for: question)
        guard question.scale == .scaleFree else { return base }
        switch base {
        case .length, .girth, .area, .volume:
            return .ratio
        default:
            return base
        }
    }

    /// The unit a property is expressed in, given the question's scale class.
    ///
    /// A scale-free question is never in millimetres, whatever its property.
    /// That is the whole meaning of `SF`, and it is why this takes the question
    /// rather than only the property.
    static func unit(for property: Measurand.Property, question: Question) -> MeasurandUnit {
        if question.metric == .ordinalOnly { return .ordinal }
        switch property {
        case .grade:
            return .ordinal
        case .ratio:
            return .ratio
        case .count:
            return .count
        case .density:
            return .perSquareMillimetre
        case .angle:
            return .degree
        case .colour, .texture, .contour:
            // No validated physical unit; the corpus classes these `C`
            // (constructed) and `MeasurementPlan.Caveat.unvalidatedMetric` says
            // so on every plan that uses one.
            return .ratio
        case .length, .girth:
            return question.scale == .scaleFree ? .ratio : .millimetre
        case .area:
            return question.scale == .scaleFree ? .ratio : .squareMillimetre
        case .volume:
            return .millilitre
        }
    }

    /// Whether a rise in this measure is an improvement.
    ///
    /// Cannot be inferred from the sign — a rising firmness score and a rising
    /// redness score point in opposite directions — so it is a keyword list
    /// over the *thing being measured*, and it defaults to false, which is the
    /// safe direction: mislabelling a genuine improvement as "worse" is a
    /// smaller harm than congratulating someone on a deterioration.
    static let higherIsBetterKeywords = [
        "muscle", "growth", "grow", "fuller", "vascular", "definition",
        "sharper", "symmetr", "density", "hair count", "volume", "firmness",
        "lat", "delt", "trap", "calf", "forearm", "glute",
    ]

    static func higherIsBetter(_ question: Question) -> Bool {
        let haystack = (question.target + " " + question.text).lowercased()
        return higherIsBetterKeywords.contains { haystack.contains($0) }
    }

    /// Views required for a question.
    static func views(for question: Question) -> [String] {
        let haystack = (question.target + " " + question.text + " "
            + (question.note ?? "")).lowercased()
        if haystack.contains("lateral") || haystack.contains("side view") {
            return ["front", "left", "right"]
        }
        if question.primitives.contains(.bilateralComparison) { return ["front"] }
        if question.captureCost >= 3 { return ["front", "left-three-quarter"] }
        return ["front"]
    }

    /// Whether a neutral expression is required.
    ///
    /// The corpus flags this in prose — "Expression-dependent; requires
    /// neutral-face gating" — so the note is the source rather than a guess.
    static func needsNeutralExpression(_ question: Question) -> Bool {
        let note = (question.note ?? "").lowercased()
        if note.contains("expression") || note.contains("neutral") { return true }
        let target = question.target.lowercased()
        return target.contains("nasolabial") || target.contains("lip")
            || target.contains("perioral")
    }

    /// Hours since exercise below which the reading is confounded.
    ///
    /// The corpus states the mechanism: "Acute exercise raises muscle thickness
    /// ~10%: must gate on time-since-training." Four hours is a judgement, and
    /// is flagged as such.
    ///
    /// PROVENANCE: the *existence* of the gate is `[paper]` via the corpus
    /// note; the four-hour figure is `[inference]`.
    static func exerciseGate(_ question: Question) -> Double? {
        let haystack = ((question.note ?? "") + " " + question.text).lowercased()
        guard haystack.contains("pump") || haystack.contains("time-since-training")
            || haystack.contains("acute exercise") else { return nil }
        return 4
    }

    /// What to ask when a question is ambiguous.
    static func clarificationOptions(for question: Question) -> [String] {
        let haystack = (question.target + " " + question.text).lowercased()
        if haystack.contains("skin") && !haystack.contains("tone") {
            return ["Breakouts", "Redness", "Texture", "Even tone"]
        }
        if haystack.contains("better") || haystack.contains("worse") {
            return ["Compared with my last photo", "Compared with a month ago",
                    "Compared with my very first photo"]
        }
        if question.primitives.contains(.bilateralComparison) {
            return ["Compare left and right now", "Track one side over time"]
        }
        if question.stationarity == .ephemeral {
            return ["Right now", "At the same time each day"]
        }
        return ["Yes, measure it", "Tell me more first"]
    }
}
