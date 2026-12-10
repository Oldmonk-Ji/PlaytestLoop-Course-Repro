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
