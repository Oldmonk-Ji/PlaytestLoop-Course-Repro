"""Recompute the four completed formal rounds from the score checkpoint."""
import json
from pathlib import Path
from statistics import mean

runs = json.loads((Path(__file__).parent / "evidence/formal25.json").read_bytes())["rounds"]
assert [r["round"] for r in runs] == [1, 2, 3, 4]
indexed = [{x["task"]: x for x in r["tasks"]} for r in runs]
assert all(len(i) == 25 and set(i) == set(indexed[0]) for i in indexed)
common = set.intersection(*({t for t, x in i.items() if x["overall"] is not None} for i in indexed))
assert len(common) == 23
for i, run in zip(indexed, runs):
    print(f"R{run['round']}  25 closed / {len(common)} paired  mean={mean(i[t]['overall'] for t in sorted(common)):.5f}")
