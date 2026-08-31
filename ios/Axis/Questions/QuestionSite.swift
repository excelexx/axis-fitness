import Foundation

/// What part of a person a question is asking about, and whether Axis can see
/// it at all.
///
/// ## Why the primitives were not enough
///
/// `QuestionPrimitive` answers "does Axis have this kind of measurement?" —
/// landmark geometry, regional colour, blob counting. `Question.answerability`
/// was computed from those alone, and it overclaimed badly, because a primitive
/// is only ever available *for some anatomy*.
///
/// The catalogue was reporting eighteen questions as answerable today. Among
/// them:
///
///  - *can I lift my arm higher than last week*, on the strength of `P3`,
///    landmark angles — whose witness is `SkinLandmarks`, which finds **faces**.
///    There is no shoulder in it.
///  - *are my eyes less red than yesterday*, on `P4`, regional colour. The
///    sclera is not in any region: eyes are **occluders**, cut out of the skin
///    mask before a single colour statistic is taken.
///  - *is my hairline lower after FFS*, on landmark geometry. Vision does not
///    report the trichion at all, and `SkinFrame.foreheadHeight` is the
///    constant `0.95` standing in for it.
///  - *how many hairs did I lose in the shower today*, on `P5`, blob counting —
///    whose witness counts blobs **inside a registered facial ROI**. A shower
///    floor is not one.
///
/// Every one of those was a confident claim that Axis could answer a question
/// it cannot see the subject of. So the site is a second axis of availability,
/// and answerability is the weakest of the two.
///
/// ## Why this is a table and not an inference
///
/// The corpus's `target` column is free text written for a human reader —
/// "scleral vessel redness", "trichion position", "whole physique". Matching
/// keywords against it would be a guess dressed as a derivation, and the cost
/// of guessing wrong is exactly the overclaim this type exists to stop.
///
/// So the assignment is explicit, one token per question, in
/// `Tools/generate_questions.py`. It is emitted into the generated catalogue,
/// and `make questions` fails if a corpus row has no site or a site names a row
/// that no longer passes the filter — the same both-directions check the
/// refusal list gets.
enum QuestionSite: String, CaseIterable, Identifiable, Sendable {

    /// Geometry among the landmarks Vision reports on a face: pupils, eye and
    /// lip outlines, brows, nose, the jaw contour.
    case facialLandmark

    /// Skin surface inside the named facial regions.
    case facialSkin

    /// Skin, somewhere the corpus does not specify. Works if it happens to be
    /// on the face.
    case unspecifiedSkin

    /// The outline of a body: torso, limbs, neck, anything outside the facial
    /// landmark set.
    case bodySilhouette

    /// A patch the person points at rather than one Axis can name.
    case pointedROI

    /// The surface of a facial feature that is cut out of the skin mask —
    /// sclera, lip vermilion, the nostril opening.
    case facialFeatureSurface

    /// The hairline: trichion, part line.
    case hairline

    /// Hair itself — density, length, colour fraction — on the head, brow,
    /// lash or beard.
    case hair

    /// Teeth and the dental midline.
    case teeth

    /// Skin surface anywhere that is not the face.
    case bodySkin

    /// The circumference of a limb.
    case limbGirth

    /// Fingers, toes, hands, feet.
    case extremity

    /// Something not attached to the person at all.
    case external

    /// Not an observable. Lean mass, apparent age, causal attribution.
    case notAnObservable

    var id: String { rawValue }

    /// What the person is told is being looked at.
    var plainName: String {
        switch self {
        case .facialLandmark: return "the features of your face and where they sit"
        case .facialSkin: return "the skin on your face"
        case .unspecifiedSkin: return "skin, wherever this is"
        case .bodySilhouette: return "the outline of your body"
        case .pointedROI: return "a spot you point at"
        case .facialFeatureSurface: return "the surface of your eyes, lips or nostrils"
        case .hairline: return "your hairline"
        case .hair: return "hair itself"
        case .teeth: return "your teeth"
        case .bodySkin: return "skin somewhere other than your face"
        case .limbGirth: return "the thickness of an arm or a leg"
        case .extremity: return "a finger, toe, hand or foot"
        case .external: return "something that is not on you"
        case .notAnObservable: return "something a photograph does not show"
        }
    }

    /// Whether Axis can see this part of a person.
    ///
    /// Deliberately the same three states as `QuestionPrimitive.Availability`,
    /// so the two combine without a special case.
    var availability: QuestionPrimitive.Availability {
        switch self {
        case .facialLandmark, .facialSkin:
            return .present
        case .unspecifiedSkin, .bodySilhouette, .pointedROI:
            return .restricted
        case .facialFeatureSurface, .hairline, .hair, .teeth, .bodySkin,
             .limbGirth, .extremity, .external, .notAnObservable:
            return .absent
        }
    }

    /// A Swift declaration that can see this site, checked to exist by
    /// `Tools/check-questions.sh`.
    var witness: String? {
        switch self {
        case .facialLandmark: return "SkinLandmarks"
        case .facialSkin: return "SkinRegions"
        case .unspecifiedSkin: return "SkinRegions"
        case .bodySilhouette: return "BodyAnalysisEngine"
        case .pointedROI: return "SkinRegions"
        case .facialFeatureSurface, .hairline, .hair, .teeth, .bodySkin,
             .limbGirth, .extremity, .external, .notAnObservable:
            return nil
        }
    }

    /// Exactly how narrow the view of this site is.
    var restriction: String? {
        switch self {
        case .unspecifiedSkin:
            return "Axis measures skin on the face. If what you are asking "
                + "about is somewhere else, it cannot see it — and the question "
                + "as the corpus records it does not say where."
        case .bodySilhouette:
            return "Body outlines yield two released 2D landmark ratios and "
                + "nothing else. Every circumference the engine declares is "
                + "withheld until an extractor and route-specific validation "
                + "exist."
        case .pointedROI:
            return "Axis re-finds named anatomical regions of the face. It "
                + "cannot re-find a patch you point at, so it can measure "
                + "where you pointed once and not the same place again."
        case .facialLandmark, .facialSkin, .facialFeatureSurface, .hairline,
             .hair, .teeth, .bodySkin, .limbGirth, .extremity, .external,
             .notAnObservable:
            return nil
        }
    }

    /// Why Axis cannot see this site.
    var absenceReason: String? {
        switch self {
        case .facialFeatureSurface:
            return "Eyes, brows and lips are cut out of the measured area "
                + "before anything is read from it — they are not skin, and "
                + "leaving them in would put lip colour into every cheek "
                + "reading. That also means their own surface is never "
                + "measured."
        case .hairline:
            return "The face detector reports brows, eyes, nose, lips and the "
                + "jaw. It does not report where your hair starts, and Axis "
                + "stands a fixed estimate in for it — which is fine for "
                + "placing a forehead region and useless for measuring a "
                + "hairline that moves."
        case .hair:
            return "Axis measures skin. Hair is excluded from the measured "
                + "area by colour, which is what keeps it out of every other "
                + "reading, and there is no counter or density measure for it."
        case .teeth:
            return "There is no dental landmark of any kind. Teeth are inside "
                + "the lip outline, which is itself excluded."
        case .bodySkin:
            return "The region map is a facial one. There is no equivalent for "
                + "an arm, a back or an abdomen, so there is nowhere to take a "
                + "skin reading from."
        case .limbGirth:
            return "BodyAnalysisMetricID declares ten circumferences and "
                + "withholds all ten: there is no extractor, and a "
                + "circumference from a single casual photo has no validation "
                + "behind it."
        case .extremity:
            return "Nothing locates a hand, a foot, or the individual digits "
                + "on either."
        case .external:
            return "This asks about something separated from you. Axis "
                + "measures a person in a photograph and has no way to find, "
                + "or count, an object that is not one."
        case .notAnObservable:
            return "There is nothing here for a camera to see. The answer "
                + "would have to come from a different kind of evidence "
                + "entirely."
        case .facialLandmark, .facialSkin, .unspecifiedSkin, .bodySilhouette,
             .pointedROI:
            return nil
        }
    }
}
