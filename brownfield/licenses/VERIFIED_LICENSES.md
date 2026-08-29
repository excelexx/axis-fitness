# Verified licences

First-hand fetches. Generated 2026-08-28 by `probes/verify-licenses.sh`.
Tag these `[our-verification]` when citing. Re-run before committing to anything.

## Source-code licences (repository LICENSE file)

| Project | LICENSE says | URL |
| --- | --- | --- |
| SAM2 (Meta) | Apache License | https://raw.githubusercontent.com/facebookresearch/sam2/main/LICENSE |
| DINOv2 (Meta) | Apache License | https://raw.githubusercontent.com/facebookresearch/dinov2/main/LICENSE |
| Depth-Anything-V2 | Apache License | https://raw.githubusercontent.com/DepthAnything/Depth-Anything-V2/main/LICENSE |
| Sapiens (Meta) | Creative Commons Attribution-NonCommercial 4.0 International | https://raw.githubusercontent.com/facebookresearch/sapiens/main/LICENSE |
| MediaPipe (Google) | Apache License | https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/LICENSE |
| GroundingDINO | Apache License | https://raw.githubusercontent.com/IDEA-Research/GroundingDINO/main/LICENSE |
| Ultralytics YOLO | GNU AFFERO GENERAL PUBLIC LICENSE | https://raw.githubusercontent.com/ultralytics/ultralytics/main/LICENSE |
| SuperGluePretrainedNetwork | ACADEMIC OR NON-PROFIT ORGANIZATION NONCOMMERCIAL RESEARCH USE ONLY | https://raw.githubusercontent.com/magicleap/SuperGluePretrainedNetwork/master/LICENSE |
| LightGlue | Apache License | https://raw.githubusercontent.com/cvg/LightGlue/main/LICENSE |
| OpenCV | Apache License | https://raw.githubusercontent.com/opencv/opencv/4.x/LICENSE |
| Open3D | The MIT License (MIT) | https://raw.githubusercontent.com/isl-org/Open3D/main/LICENSE |
| trimesh | The MIT License (MIT) | https://raw.githubusercontent.com/mikedh/trimesh/main/LICENSE.md |
| ANTsPy | Apache License | https://raw.githubusercontent.com/ANTsX/ANTsPy/master/LICENSE |
| CellProfiler | The BSD 3-Clause License | https://raw.githubusercontent.com/CellProfiler/CellProfiler/main/LICENSE |

## Model-weight licences (HuggingFace `license:` tag)

**This is the table that matters.** A permissive repo licence above says
nothing about the row you need here.

| Model | HF repo | Weights licence |
| --- | --- | --- |
| Depth Anything V2 Small | `depth-anything/Depth-Anything-V2-Small` | apache-2.0 |
| Depth Anything V2 Base | `depth-anything/Depth-Anything-V2-Base` | cc-by-nc-4.0 |
| Depth Anything V2 Large | `depth-anything/Depth-Anything-V2-Large` | cc-by-nc-4.0 |
| Apple Depth Pro | `apple/DepthPro` | apple-amlr |
| SAM 2.1 Hiera Large | `facebook/sam2.1-hiera-large` | apache-2.0 |
| DINOv2 base | `facebook/dinov2-base` | apache-2.0 |
| DINOv3 ViT-B/16 | `facebook/dinov3-vitb16-pretrain-lvd1689m` | other |
| Sapiens pose 1B | `facebook/sapiens-pose-1b` | cc-by-nc-4.0 |
| Grounding DINO tiny | `IDEA-Research/grounding-dino-tiny` | apache-2.0 |
| Florence-2 large | `microsoft/Florence-2-large` | mit |

## Notes

- `other` on a HuggingFace tag means a bespoke licence file — read it in full.
  DINOv3 and the SAM 3 family both use custom terms.
- A 404 means the path moved, not that the project is unlicensed.
- Weight licences propagate. A permissively-licensed wrapper around
  non-commercial weights is non-commercial in practice, which is how the
  SMPL/MANO restriction reaches most of the human-mesh ecosystem.
