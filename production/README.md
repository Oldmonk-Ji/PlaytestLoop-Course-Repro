# Authorized production execution

The parent README gives a credential-free path for graders. Live reruns
require a separately authorized deployment.

## Workflow

1. The coordinator freezes 100 task IDs and one round. It resolves each
   parent from the preceding round's retained digest, checks the game and
   trace hashes, and carries forward the unchanged routing snapshot.
2. Four recording slots use private Xvfb displays and the pinned recorder.
   Each slot checks network isolation and binds actual inputs to the video.
3. One coordinator serializes paid Builder and optional Playtester calls.
   A live probe requires a registered goal and an actual Builder request.
   The Builder parser uses exact source ranges and the existing patch
   safety rules. Known per-game failures are documented and isolated.
4. A separate independent judge scores the freshly recorded original and
   candidate against their frozen rubric. The judge does not select the
   retained build. The retained score references the selected arm.
5. The audit recomputes receipt, video, input, and sampled-frame hashes.
   Unreconciled transport or billing stops new dispatch.

## Provisioning

Use [the configuration example](deployment.example.json) to make a local
file outside Git. The reviewed copy preserves existing runtime interfaces.
It requires an installed, authorized Windows benchmark environment with
Python 3.11, original GameCraft archive and judge CLI, a pinned Infini
recorder, and the Seeta bridge for optional live probes. The short_code
directory supplies short_run.py, paths.py, review_entry.py, and v2_accept.py.
The route_code directory supplies four_slot_entry.py, two_slot_judge.py,
and their shared runtime. These upstream modules still use deployment-specific
paths. An ordinary clone is sufficient for offline scoring reproduction.

The pinned Infini runtime has Godot 4.6.2, gamecraft-bench/gamecraft_bench,
xdeb, env, ffmpeg-static, and the matching execution tools. Set a dedicated
remote output directory, a verified SSH alias, and eight approved CPU
cores (two per slot). The host needs systemd-run --user and bwrap. Local
output and the short Builder staging directory must share a Windows drive.
The previous run must contain a completed integrity audit and its retained
game packages.

~~~powershell
$env:RSI100_PRODUCTION_CONFIG = 'C:\approved\deployment.json'
python -B experiments/frozen100/production/coordinator.py --execute
~~~

The same command resumes matching persisted claims after the previous
coordinator has exited. The report-only mode rebuilds an existing CSV
from saved case receipts. Do not run it on the live worker's output path.
Output files include state.json, blocked.json, and results.csv.

## Seal and export

~~~powershell
python -B experiments/frozen100/production/audit_scores.py
python -B experiments/frozen100/production/enrich_report.py
python -B experiments/frozen100/export_scores.py C:\approved\run experiments/frozen100/evidence/round-02.json
python -B experiments/frozen100/verify.py experiments/frozen100/evidence/round-02.json --previous experiments/frozen100/evidence/round-01.json
~~~

[Source fingerprints](deployed-source-hashes.json) identify the actual
pre-configuration-extraction runner. Credential-free verification and
tests use the real sealed export. The production copy has configuration
and static checks; fresh live reproduction still depends on the installed
environment above.
