# Public checkpoints for three component studies

Run `python -B verify_components.py` from the repository root. The script uses
only the Python standard library and recomputes the principal narrative,
retrieval, and visual-review numbers cited in the paper's main text. These
checkpoints contain scores and decisions, not model requests or game media.

- `narrative-300.csv`: 300 task-condition score rows (100 matched summaries,
  three arms), exported from the narrative release
  `nowayell/cml-benchmark-20261125`, file
  `docs/validation/cml-project-method-20261120.csv`.
- `retrieval-three.json`: three pairs of 200-step milestone curves and elapsed
  times, selected from `lizhoutong/reference-library`, file
  `docs/member2/results/metrics.json`. The separate Wood retest is excluded,
  matching the paper's main comparison.
- `visual-review-720.json`: stripped decision rows from the visual-review
  archive at commit `f42968b`. This public copy retains only split, prompt,
  item ID, medium, ground-truth label, prediction, confusion category, and
  correctness. Provider request IDs, raw answers, URLs, usage and media were
  removed.

The standalone 140-task Builder figures are author-reported aggregates in the
paper. Its task-level scoring export was unavailable, so this repository
cannot independently recompute that study's mean. The public first-round
100-task GameCraft comparison and 25-task formal score series have separate
verifiers in the repository root. No checker here reruns paid model inference,
video capture, or visual judgment.
