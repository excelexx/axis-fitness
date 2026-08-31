#!/usr/bin/env bash
#
# The shipped refusal list matches the research that justifies it.
#
# WHY THIS EXISTS
#
# `RefusalCatalogue` is the app declining to answer twenty-six questions.
# `brownfield/expansion/question_corpus.py` is why: those are the rows carrying
# `snr = "U"` -- the effect is below measurement error at the horizon asked
# about, or there is no optical observable at all.
#
# Two hand-maintained lists that are supposed to agree do not stay agreeing.
# This repo has already paid for that twice in one week: a backup that stopped
# covering four vault fields, and a shim that stopped matching the type it
# stood in for. Neither reported anything.
#
# The failure here would be quieter than both. A question that becomes
# detectable stays refused, so the app declines something it could now answer;
# or a new undetectable question is added to the corpus and the app answers it
# anyway -- which is the direction that produces "confident noise that users
# will read as progress", the exact outcome CONSUMER_REFRAME.md ยง2.1 says the
# refusal list exists to prevent.
#
# So the check runs in both directions and names the ids.
set -euo pipefail
cd "$(dirname "$0")/../.."
exec python3 ios/Tools/refusal_drift.py "$@"
