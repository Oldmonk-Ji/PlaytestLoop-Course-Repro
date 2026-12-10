# RSI4Game course reproduction

The default grading workflow uses Python 3.10 or later and the standard
library. It requires no model account, GPU, or environment installation
beyond Python. From a clean clone run:

    python -B verify_formal25.py
    python -B verify.py evidence/round-01.json
    python -B -m unittest discover -s tests -v

Expected formal means on the 23 common scored tasks, in rounds 1–4:
22.31697, 22.01685, 22.42083, 22.71280. The fresh frozen-100 run has
74 candidate pairs and 96 retained pairs, with mean changes +0.25988846
and +0.20033069 points, respectively. Missing scores remain null.

The checkpoints contain task IDs, score dimensions and cryptographic
references. These commands verify and recompute the two main result tables.
They do not rerun benchmark games or the independent model judges. Raw video,
provider replies, and the private execution environment are not distributed.
The production sources document the coordinator and recorder. A fresh
end-to-end rerun still needs the separately provisioned benchmark runtime,
original build archive, and authorized model and judge services.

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

## Dependencies for a full new benchmark run

The headless check above needs only Python and Godot. Production scoring also
needs the full authorized 25/100-task build and rubric archive, the private
short-run bootstrap and replay routing modules, compatible Linux recording
tools (Xvfb, FFmpeg and the isolated runner), the live-game bridge, and
authorized Builder/Playtester and independent judge access. See
[production setup](production/README.md) and its configuration template.
This release includes one original/candidate case and sealed score exports;
it does not include the remaining private builds, raw video, or service
credentials. The main score tables can be verified from clean checkout.
Generating them again by a fresh end-to-end benchmark is not supported by
this public repository alone.
