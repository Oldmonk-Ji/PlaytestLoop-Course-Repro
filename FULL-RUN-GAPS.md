# Fresh-run status and exact boundary

This release supports clean-clone verification of the reported aggregate
tables and every frozen original input, plus regeneration of one authentic
archived Builder candidate and independent **arithmetic** verification of
its sealed per-demo judge scores. `sample/reproduce.py --godot PATH` also
imports and launches that regenerated candidate with Godot 4.6.2.

It does not claim that a clean clone can issue a fresh Builder request,
record a benchmark MP4, and obtain the same independent model scores.

| Stage | Included | Remaining external requirement |
|---|---|---|
| 100 original Godot builds, traces, instructions and rubric | Exact bytes and hash-checked lock | Godot 4.6.2 executable for game execution |
| One authentic candidate | Archived patch, exact candidate manifest, deterministic regeneration | Fresh Builder inference needs the experiment's short-run adapter and its authorized model account |
| Benchmark recorder | Apache-2.0 GameCraft-Bench verifier source | Linux Xvfb, xdotool, FFmpeg, Godot; exact prior deployment also used a private isolated recording route |
| Rubric aggregation | Public rubric, offline arithmetic audit, and an OpenAI judge adapter with a selectable model ID | A fresh visual judgment can use the documented `gpt-6-sol` image-input API with the grader's own API access. The original subscription responses, sampled frames, and exact provider snapshot are not public, so new API judgments are a separate run rather than byte-identical historical scores. |
| Full 100-task rerun | Task lock, source builds and score exports | Original routing/ledger/claims, model identities and permitted accounts; sealed videos and raw subscription requests are not public |

The upstream verifier is pinned to GameCraft-Bench commit
`d64cc5d817bd331a840a378e6e42c873b1139055`. Its built-in Linux
recording and judge CLI can be inspected under `vendor/gamecraft_bench/verifier`.
Using its stub judge is useful for plumbing tests, but is **not** a
reproduction of the reported independent scores. The OpenAI adapter supports
`--judge openai --judge-model gpt-6-sol` with separately provisioned API
access. This enables a fresh Sol assessment when the game, trace, rubric,
recording tools, and sampled frames are supplied; it does not recover the
original subscription response. Its frozen
rubric build command uses `/workspace/game`; an operator must bind that path
or prepare an equivalent local-path copy of the rubric while retaining the
published original hash. The private production adapter did the latter.

The included sample result contains requirement scores and rationales, but
the raw video and sampled frames were not published. The arithmetic audit
therefore checks internal consistency and provenance, not whether those
visual judgments were correct. No claim of a new model evaluation should be
made from it.

## Checked on a fresh Windows clone

Run these from the repository root:

```
python -B tools/verify_public_inputs.py
python -B sample/reproduce.py --godot PATH_TO_GODOT_4_6_2
python -B replay/run.py --godot PATH_TO_GODOT_4_6_2
python -B verify_formal25.py
python -B verify.py evidence/round-01.json
python -B -m unittest discover -s tests -v
```

The bundled benchmark recorder imports `fcntl` and requires Linux. On a
Windows-only clone it fails before video capture; this is a documented
platform dependency, not a successful recording. Reproducing the original
fresh experimental score requires the missing model interface and media
evidence above, even after a Linux recorder is available.
