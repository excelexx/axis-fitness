#!/usr/bin/env bash
# Re-verify every row this session added to reports/SOURCE_CATALOG.json.
#
# WHY THIS EXISTS
# STATE.md, "Known weaknesses of this corpus": "Almost nothing here is first-hand.
# One probe, 24 artefacts." The 297 rows added on 2026-08-31 are first-hand, and
# this script is what makes that checkable rather than a claim. Licences and repo
# health drift; re-run before betting on any row.
#
#   ./verify-sources-2026-08-31.sh            # check every repo row
#   ./verify-sources-2026-08-31.sh --papers   # also re-resolve the DOI/arXiv/PMID rows
#
# Requires: gh (authenticated), python3. Exits non-zero if any row has drifted.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CATALOG="$HERE/../reports/SOURCE_CATALOG.json"
STAMP="2026-08-31"
DO_PAPERS=0
[ "${1:-}" = "--papers" ] && DO_PAPERS=1

command -v gh >/dev/null || { echo "FATAL: gh not on PATH"; exit 2; }
gh auth status >/dev/null 2>&1 || { echo "FATAL: gh is not authenticated"; exit 2; }

echo "== re-verifying rows accessed $STAMP against $CATALOG =="

python3 - "$CATALOG" "$STAMP" "$DO_PAPERS" <<'PY'
import json, re, subprocess, sys, urllib.request, urllib.parse, urllib.error, time
from concurrent.futures import ThreadPoolExecutor

catalog, stamp, do_papers = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
rows = json.load(open(catalog))
mine = [r for r in rows if any(c.get("accessed") == stamp for c in r.get("claims", []))]
repos  = [r for r in mine if r.get("role") != "literature"]
papers = [r for r in mine if r.get("role") == "literature"]
print(f"   {len(repos)} repo rows, {len(papers)} literature rows\n")

drift = []

def slug(r):
    m = re.search(r"github\.com/([^/]+/[^/#?]+)", r["urls"][0])
    return m.group(1) if m else None

def check_repo(r):
    s = slug(r)
    if not s:
        return (r["id"], "no github url in row")
    try:
        j = json.loads(subprocess.run(["gh", "api", f"repos/{s}"],
                                      capture_output=True, text=True, timeout=60).stdout)
    except Exception as e:
        return (r["id"], f"fetch failed: {e}")
    if "id" not in j:
        return (r["id"], f"repo no longer resolves ({j.get('message')})")

    problems = []
    spdx = (j.get("license") or {}).get("spdx_id")
    recorded = (r["licenses"]["code"] or "")
    # only compare when the row recorded a clean SPDX id; bespoke licences were read by hand
    if spdx and spdx not in ("NOASSERTION", "NONE") and recorded and spdx.split("-")[0].lower() \
            not in recorded.lower().replace(" ", "-"):
        problems.append(f"licence drift: API says {spdx}, row says {recorded!r}")
    was_archived = r["maintained"].get("archived")
    if was_archived is not None and bool(j.get("archived")) != bool(was_archived):
        problems.append(f"archived flag changed: now {j.get('archived')}, row says {was_archived}")
    return (r["id"], "; ".join(problems)) if problems else None

with ThreadPoolExecutor(max_workers=8) as ex:
    for res in ex.map(check_repo, repos):
        if res:
            drift.append(res)
            print(f"   DRIFT  {res[0]}: {res[1]}")

def resolve_with_backoff(opener, attempts=4):
    """Return the parsed response, or raise. Retries only on HTTP 429.

    A rate limit is not a dead identifier, and reporting it as one is worse
    than not checking at all: the point of this script is that a DRIFT line
    means something. Crossref throttles a burst of roughly a hundred lookups,
    which is the size of the literature set, so without this a full run
    produced a handful of failures that a re-run silently cleared -- the exact
    shape of a flaky check nobody ends up believing.
    """
    for attempt in range(attempts):
        try:
            return opener()
        except urllib.error.HTTPError as e:
            if e.code != 429 or attempt == attempts - 1:
                raise
            time.sleep(2 ** attempt * 2)
    raise RuntimeError("unreachable")


if do_papers:
    print("\n   re-resolving literature rows")
    for r in papers:
        ident = r["version_or_sha"]
        try:
            if ident.startswith("arXiv:"):
                aid = ident.split(":", 1)[1]
                x = urllib.request.urlopen(
                    f"http://export.arxiv.org/api/query?id_list={aid}&max_results=1", timeout=60
                ).read().decode()
                ok = "<entry>" in x and "<title>" in x.split("<entry>")[1]
                time.sleep(3.5)
            elif ident.startswith("pmid:"):
                # A minority of the clinical rows have no DOI at all -- older
                # journal articles often do not. Without this branch they fell
                # through to the Crossref call below, which 404s on a PMID and
                # reported drift on a row that was perfectly fine.
                pmid = ident.split(":", 1)[1]
                req = urllib.request.Request(
                    "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi"
                    f"?db=pubmed&retmode=json&id={urllib.parse.quote(pmid)}",
                    headers={"User-Agent": "axis-brownfield/1.0"})
                j = resolve_with_backoff(
                    lambda: json.load(urllib.request.urlopen(req, timeout=45)))
                ok = pmid in j.get("result", {}) and "error" not in j["result"].get(pmid, {})
                time.sleep(0.4)
            else:
                doi = ident.split(":", 1)[1]
                req = urllib.request.Request(
                    f"https://api.crossref.org/works/{urllib.parse.quote(doi)}",
                    headers={"User-Agent": "axis-brownfield/1.0"})
                ok = "message" in resolve_with_backoff(
                    lambda: json.load(urllib.request.urlopen(req, timeout=45)))
                time.sleep(0.3)
        except Exception as e:
            ok = False
            print(f"   DRIFT  {r['id']}: {ident} did not resolve ({e})")
        if not ok:
            drift.append((r["id"], f"{ident} did not resolve"))

print()
if drift:
    print(f"!! {len(drift)} row(s) drifted since {stamp}. Update the catalog before relying on them.")
    sys.exit(1)
print(f"OK — all {len(repos) + (len(papers) if do_papers else 0)} checked rows still match the catalog.")
PY
