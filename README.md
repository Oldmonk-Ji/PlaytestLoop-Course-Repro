# PlaytestLoop course reproduction

The default grading workflow uses Python 3.10 or later and the standard
library. It requires no model account, GPU, or environment installation
beyond Python. From a clean clone run:

    python -B verify_formal25.py
    python -B verify.py evidence/round-01.json
python -B verify_components.py
    python -B -m unittest discover -s tests -v

Expected formal means on the 23 common scored tasks, in rounds 1–4:
22.31697, 22.01685, 22.42083, 22.71280. The fresh frozen-100 run has
74 candidate pairs and 96 retained pairs, with mean changes +0.25988846
and +0.20033069 points, respectively. Missing scores remain null.

The checkpoints contain task IDs, score dimensions and cryptographic
references. These commands verify and recompute the two main result tables.
They do not rerun benchmark games or the independent model judges. Raw video,
provider replies, and the private execution environment are not distributed.
The production sources document the coordinator and recorder. All 100 frozen
original builds, traces, task descriptions and rubrics are now included.
The benchmark verifier source is pinned in `vendor/`. A fresh model rerun
still needs the separately provisioned experimental adapter and authorized
Builder and independent judge services.

## Frozen inputs and one archived decision

From a clean clone, without an account, run:

    python -B tools/verify_public_inputs.py
    python -B sample/reproduce.py

The first command verifies 100/100 submission manifests, all game files and
traces, task descriptions and frozen rubric hashes. The second reapplies an
actual archived Builder edit to `cardgame-autobattler`, verifies every file
against the candidate manifest, then independently reaggregates the sealed
per-demo judge scores using the rubric. Expected original/candidate totals are
19.77083333/22.35416667 (+2.58333333). This replays an **archived decision
and score**, not new model inference. Raw video, sampled images and the
subscription judge interface are not distributed; a fresh judge may differ.
Only the separate scoring stage should receive the rubric.

The project-authored games and traces are included. Task descriptions, rubrics
and the vendored verifier come from FreedomIntelligence/GameCraft-Bench commit
`d64cc5d817bd331a840a378e6e42c873b1139055`, Apache-2.0; see
`frozen100-final/GAMECRAFT-BENCH-LICENSE` and `vendor/LICENSE`. Upstream
solution files are excluded.

## Run a real game from the included builds

Install the official Godot 4.6.2 stable console executable for your platform
from https://github.com/godotengine/godot-builds/releases/tag/4.6.2-stable.
Python needs no packages. From this repository:

    python -B replay/run.py --godot /absolute/path/to/godot

On Windows pass the absolute path to the extracted console executable.
The script stages both frozen Godot builds in temporary directories,
checks every file against the submission manifests, imports both games,
then drives the unchanged title-to-play trace through Godot's input queue.
It requires 18 key presses and the title -> song selection -> gameplay
transition in both arms. The receipt also records later observed states.

The original is from the frozen 100-task cohort. The candidate is the
separate short-run selection-marker revision, not a candidate from the
reported 100-task first round. This test verifies engine startup and input
delivery. It does not capture benchmark video, test whether the marker is
visually legible, dispatch an agent, regenerate a patch, or call the judge.
The two main score tables are reproduced by the offline commands above.
For an optional fresh assessment, the vendored verifier has an OpenAI judge
adapter accepting `--judge openai --judge-model gpt-6-sol`; see
`FULL-RUN-GAPS.md` for the recording and access requirements. Fresh API
scores are new results and are kept separate from the sealed paper scores.

The additional `verify_components.py` command recomputes the paper's
narrative, retrieval, and visual-review component results from public
row-level checkpoints under `components/`. The standalone 140-task Builder
aggregate is author-reported; its task-level scoring export is unavailable.

## Dependencies for a full new benchmark run

The headless check above needs only Python and Godot. Production scoring also
needs the private short-run bootstrap and replay routing modules, compatible Linux recording
tools (Xvfb, FFmpeg and the isolated runner), the live-game bridge, and
authorized Builder/Playtester and independent judge access. See
[production setup](production/README.md) and its configuration template.
This release includes all 100 original cases, one reproducible archived
candidate decision, frozen rubrics and sealed score exports. It excludes raw
video, provider requests and credentials. The main score tables can be verified
from a clean checkout. Fresh candidate generation, video recording and model
judging still need external accounts and the original experiment adapter.
The public checkout alone does **not** yet support the full fresh sequence.
