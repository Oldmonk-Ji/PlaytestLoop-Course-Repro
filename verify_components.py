"""Recompute the three component results with public row-level checkpoints."""

import csv
import json
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean


ROOT = Path(__file__).resolve().parent / "components"


def narrative():
    with (ROOT / "narrative-300.csv").open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.DictReader(f))
    arms = {arm: [row for row in rows if row["arm"] == arm] for arm in "ABC"}
    assert len(rows) == 300 and all(len(arms[arm]) == 100 for arm in arms)
    assert all(len({row["imdb_id"] for row in arms[arm]}) == 100 for arm in arms)
    fields = [key for key in rows[0] if key.startswith(("dc", "cc", "pr"))]
    assert len(fields) == 8
    b = {field: mean(float(row[field]) for row in arms["B"]) for field in fields}
    c = {field: mean(float(row[field]) for row in arms["C"]) for field in fields}
    assert sum(c[field] > b[field] for field in fields) == 4
    assert abs(b["cc3_action_intention_alignment"] - .89085) < .00001
    assert abs(c["cc3_action_intention_alignment"] - .90394) < .00001
    print(f"Narrative: 100 matched tasks; CC3 {b['cc3_action_intention_alignment']:.5f} -> {c['cc3_action_intention_alignment']:.5f}; 4/8 metrics rise")


def retrieval():
    data = json.loads((ROOT / "retrieval-three.json").read_text(encoding="utf-8"))
    assert {p["id"] for p in data["pairs"]} == {"vending", "camping", "wood"}
    scores = defaultdict(list)
    aucs = defaultdict(list)
    minutes = defaultdict(list)
    for pair in data["pairs"]:
        for arm in "ABC":
            result = pair[arm]
            curve = result["curve"]
            denominator = result["denominator"]
            points = [item["points"] for item in curve]
            assert len(points) == 200 and [item["step"] for item in curve] == list(range(1, 201))
            assert points == sorted(points) and points[-1] == result["points_at_200"]
            assert 0 <= points[-1] <= denominator
            scores[arm].append(points[-1] / denominator * 100)
            aucs[arm].append(mean(points) / denominator * 100)
            minutes[arm].append(result["action1_to_200_seconds"] / 60)
    assert abs(mean(scores["A"]) - 24.3386243386) < 1e-6
    assert abs(mean(scores["B"]) - 31.7460317460) < 1e-6
    assert abs(mean(aucs["A"]) - 20.6798941799) < 1e-6
    assert abs(mean(aucs["B"]) - 24.2116402116) < 1e-6
    assert abs(mean(minutes["A"]) - 14.6670709389) < 1e-6
    assert abs(mean(minutes["B"]) - 15.2298442778) < 1e-6
    print(f"Retrieval: 3 games; endpoint {mean(scores['A']):.2f}% -> {mean(scores['B']):.2f}%; elapsed {mean(minutes['A']):.2f} -> {mean(minutes['B']):.2f} min")


def visual_review():
    data = json.loads((ROOT / "visual-review-720.json").read_text(encoding="utf-8"))
    rows = data["rows"]
    assert len(rows) == 720
    for arm, image_correct, clip_correct, fp, fn in (("B", 30, 11, 1, 28), ("D", 29, 12, 4, 25)):
        chosen = [row for row in rows if row["stage"] == "holdout" and row["mode"] == arm]
        assert len(chosen) == 70 and len({row["id"] for row in chosen}) == 70
        assert Counter(row["media"] for row in chosen) == {"image": 50, "clip": 20}
        assert sum(row["score"] for row in chosen if row["media"] == "image") == image_correct
        assert sum(row["score"] for row in chosen if row["media"] == "clip") == clip_correct
        assert Counter(row["category"] for row in chosen)["FP"] == fp
        assert Counter(row["category"] for row in chosen)["FN"] == fn
        assert all(row["score"] == int(row["category"] in ("TP", "TN")) for row in chosen)
        print(f"Visual review {arm}: {image_correct + clip_correct}/70, FP={fp}, FN={fn}")


if __name__ == "__main__":
    narrative()
    retrieval()
    visual_review()
