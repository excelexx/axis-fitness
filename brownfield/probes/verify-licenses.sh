#!/usr/bin/env bash
# Licence verification probe.
#
# Why this exists: the corpus repeatedly found that a repository's LICENSE file
# and its published model weights carry DIFFERENT licences, and the repo-level
# file is the one people read. Depth Anything V2 is the canonical case — the
# GitHub LICENSE is Apache-2.0, the Small checkpoint is apache-2.0, and the Base
# and Large checkpoints are cc-by-nc-4.0. Reading the repo alone gets you a
# commercially-unusable model with a permissive-looking licence.
#
# Everything this prints is a first-hand observation, tagged [our-verification]
# in the corpus — the strongest evidence class we have. Re-run before any
# licence-critical decision; these change without notice.
#
# Usage:  bash brownfield/probes/verify-licenses.sh
# Output: brownfield/licenses/VERIFIED_LICENSES.md

set -uo pipefail
OUT="$(dirname "$0")/../licenses/VERIFIED_LICENSES.md"
TODAY="$(date -u +%Y-%m-%d)"

repo_license() {
  curl -sL --max-time 20 "$2" 2>/dev/null | head -c 3000 \
    | grep -m1 -iE 'apache license|mit license|BSD |creative commons|non-?commercial|GNU AFFERO|GNU GENERAL|research purposes|proprietary' \
    | tr -d '\r' | sed 's/^[[:space:]]*//' | cut -c1-70
}

hf_license() {
  curl -sL --max-time 20 "https://huggingface.co/api/models/$1" 2>/dev/null \
    | python3 -c "import sys,json
try:
    d = json.load(sys.stdin)
    tags = [t.split(':',1)[1] for t in d.get('tags',[]) if t.startswith('license:')]
    print(','.join(tags) or 'no-license-tag')
except Exception:
    print('UNREACHABLE')" 2>/dev/null
}

{
  echo "# Verified licences"
  echo
  echo "First-hand fetches. Generated $TODAY by \`probes/verify-licenses.sh\`."
  echo "Tag these \`[our-verification]\` when citing. Re-run before committing to anything."
  echo
  echo "## Source-code licences (repository LICENSE file)"
  echo
  echo "| Project | LICENSE says | URL |"
  echo "| --- | --- | --- |"
  while IFS='|' read -r name url; do
    [ -z "$name" ] && continue
    echo "| $name | $(repo_license "$name" "$url") | $url |"
  done <<'REPOS'
SAM2 (Meta)|https://raw.githubusercontent.com/facebookresearch/sam2/main/LICENSE
DINOv2 (Meta)|https://raw.githubusercontent.com/facebookresearch/dinov2/main/LICENSE
Depth-Anything-V2|https://raw.githubusercontent.com/DepthAnything/Depth-Anything-V2/main/LICENSE
Sapiens (Meta)|https://raw.githubusercontent.com/facebookresearch/sapiens/main/LICENSE
MediaPipe (Google)|https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/LICENSE
GroundingDINO|https://raw.githubusercontent.com/IDEA-Research/GroundingDINO/main/LICENSE
Ultralytics YOLO|https://raw.githubusercontent.com/ultralytics/ultralytics/main/LICENSE
SuperGluePretrainedNetwork|https://raw.githubusercontent.com/magicleap/SuperGluePretrainedNetwork/master/LICENSE
LightGlue|https://raw.githubusercontent.com/cvg/LightGlue/main/LICENSE
OpenCV|https://raw.githubusercontent.com/opencv/opencv/4.x/LICENSE
Open3D|https://raw.githubusercontent.com/isl-org/Open3D/main/LICENSE
trimesh|https://raw.githubusercontent.com/mikedh/trimesh/main/LICENSE.md
ANTsPy|https://raw.githubusercontent.com/ANTsX/ANTsPy/master/LICENSE
CellProfiler|https://raw.githubusercontent.com/CellProfiler/CellProfiler/main/LICENSE
REPOS

  echo
  echo "## Model-weight licences (HuggingFace \`license:\` tag)"
  echo
  echo "**This is the table that matters.** A permissive repo licence above says"
  echo "nothing about the row you need here."
  echo
  echo "| Model | HF repo | Weights licence |"
  echo "| --- | --- | --- |"
  while IFS='|' read -r name repo; do
    [ -z "$name" ] && continue
    echo "| $name | \`$repo\` | $(hf_license "$repo") |"
  done <<'MODELS'
Depth Anything V2 Small|depth-anything/Depth-Anything-V2-Small
Depth Anything V2 Base|depth-anything/Depth-Anything-V2-Base
Depth Anything V2 Large|depth-anything/Depth-Anything-V2-Large
Apple Depth Pro|apple/DepthPro
SAM 2.1 Hiera Large|facebook/sam2.1-hiera-large
DINOv2 base|facebook/dinov2-base
DINOv3 ViT-B/16|facebook/dinov3-vitb16-pretrain-lvd1689m
Sapiens pose 1B|facebook/sapiens-pose-1b
Grounding DINO tiny|IDEA-Research/grounding-dino-tiny
Florence-2 large|microsoft/Florence-2-large
MODELS

  echo
  echo "## Notes"
  echo
  echo "- \`other\` on a HuggingFace tag means a bespoke licence file — read it in full."
  echo "  DINOv3 and the SAM 3 family both use custom terms."
  echo "- A 404 means the path moved, not that the project is unlicensed."
  echo "- Weight licences propagate. A permissively-licensed wrapper around"
  echo "  non-commercial weights is non-commercial in practice, which is how the"
  echo "  SMPL/MANO restriction reaches most of the human-mesh ecosystem."
} > "$OUT"

echo "wrote $OUT"
