#!/usr/bin/env bash
#
# The eighty-four offered questions against the research that justifies them.
#
# WHY THIS EXISTS
#
# `RefusalCatalogue` is the app declining twenty-six questions and
# `check-refusals.sh` keeps that list honest. This is the other half:
# `QuestionCatalogue` is the app *offering* eighty-four, and the failure modes
# are worse in this direction.
#
# A refusal that drifts costs a person an answer they could have had. An offer
# that drifts costs them a wrong one. Specifically:
#
#   - A row that stops passing the MVP filter -- because a horizon changed, or
#     an SNR was re-classified -- but stays in the catalogue, so the app keeps
#     offering a question the research no longer says is answerable.
#   - A capability cited by a primitive that gets renamed or deleted. Nothing
#     else in this repository would notice: `Question.answerability` would
#     happily keep reporting `.ready` for eleven questions resting on a type
#     that is gone. That is `VaultBackupView` again -- built, documented,
#     recorded as shipped, reachable from nothing -- with the gap on the side
#     where the app makes a claim instead of the side where it fails to.
#   - A question appearing on both this list and the refusal list, which means
#     one of the two screens is lying and there is no way to tell which.
#
# So the structural half is generated from the corpus and diffed byte-for-byte,
# and the capability half has to name a type that exists.
set -euo pipefail
cd "$(dirname "$0")/../.."
exec python3 ios/Tools/question_drift.py "$@"
