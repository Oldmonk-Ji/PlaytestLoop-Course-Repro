"""Recompute sealed frozen-100 score tables with no network access."""
import argparse
from hashlib import sha256
import json
import math
from pathlib import Path
import re
from statistics import mean, median

AXES = ("M", "D", "V", "A", "Overall")
HEX = re.compile(r"[0-9a-f]{64}")
COHORT = "a99bdbfa363a6b9e9991e57430750526ca53dc4983128afea2cbbdfb689d6a9b"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def fingerprint(value):
    return isinstance(value, str) and HEX.fullmatch(value) is not None


def score_valid(score, build, task):
    if score is None:
        return
    require(set(score) == {"build", "metrics", "receipt_sha256"}, f"{task}: invalid score shape")
    require(score["build"] == build and fingerprint(score["receipt_sha256"]), f"{task}: score identity mismatch")
    metrics = score["metrics"]
    require(set(metrics) == set(AXES), f"{task}: dimension missing")
    require(all(type(v) in (float, int) and math.isfinite(v) and 0 <= v <= 100 for v in metrics.values()),
            f"{task}: invalid score value")


def load(path, previous=None):
    path = Path(path)
    raw = path.read_bytes()
    ledger = json.loads(raw)
    require(ledger["cohort_sha256"] == COHORT, "wrong frozen cohort")
    number = ledger["round"]
    require(type(number) is int and 1 <= number <= 5, "invalid round")
    require(ledger["complete"] is True and ledger["denominator"] == 100, "run is not a complete frozen-100 round")
    tasks = ledger["tasks"]
    index = {row["task"]: row for row in tasks}
    require(len(tasks) == len(index) == 100, "expected 100 distinct tasks")
    if previous is not None:
        prior, prior_index = previous
        require(number == prior["round"] + 1 and set(index) == set(prior_index), "round lineage differs")
    for task, row in index.items():
        require(all(fingerprint(row[key]) for key in ("original", "parent", "retained", "case_sha256")),
                f"{task}: invalid build or receipt digest")
        require(row["candidate"] is None or fingerprint(row["candidate"]), f"{task}: invalid candidate digest")
        require(fingerprint(row["rubric_sha256"]) and bool(row["traces"]) and
                all(fingerprint(value) for value in row["traces"].values()), f"{task}: rubric or trace identity missing")
        if number == 1:
            require(row["parent"] == row["original"], f"{task}: first-round parent differs from original")
        if previous is not None:
            old = prior_index[task]
            require(row["parent"] == old["retained"] and row["original"] == old["original"] and
                    row["traces"] == old["traces"] and row["rubric_sha256"] == old["rubric_sha256"],
                    f"{task}: parent, input, or rubric changed")
        require(row["retained"] in (row["parent"], row["candidate"]), f"{task}: retained build was not evaluated")
        require((row["candidate"] is not None) or (row["candidate_score"] is None),
                f"{task}: candidate scored without a build")
        score_valid(row["baseline"], row["parent"], task)
        score_valid(row["candidate_score"], row["candidate"], task)
        expected = row["baseline"] if row["retained"] == row["parent"] else row["candidate_score"]
        require(row["retained_score"] == expected, f"{task}: retained score must reference its arm")
        require(row["retained"] == row["parent"] or expected is not None, f"{task}: unscored candidate promoted")
        require(not row["diagnostic_attempted"] or row["diagnostic_requested"], f"{task}: undeclared diagnostic")
    return ledger, index, sha256(raw).hexdigest()


def paired(tasks, arm):
    records = [(row["baseline"]["metrics"], row[arm]["metrics"]) for row in tasks if row["baseline"] and row[arm]]
    result = {"pairs": len(records), "metrics": {}}
    for key in AXES:
        before = [p[key] for p, _ in records]
        after = [c[key] for _, c in records]
        deltas = [c - p for p, c in zip(before, after)]
        result["metrics"][key] = {
            "before": mean(before) if before else None,
            "after": mean(after) if after else None,
            "delta": mean(deltas) if deltas else None,
            "wins": sum(d > 1e-8 for d in deltas),
            "ties": sum(abs(d) <= 1e-8 for d in deltas),
            "losses": sum(d < -1e-8 for d in deltas),
        }
    return result


def report(ledger, digest):
    rows = ledger["tasks"]
    return {
        "round": ledger["round"],
        "cohort_size": len(rows),
        "ledger_sha256": digest,
        "coverage": {key: sum(row[key] is not None for row in rows)
                     for key in ("baseline", "candidate_score", "retained_score")},
        "diagnostic_requested": sum(row["diagnostic_requested"] for row in rows),
        "diagnostic_attempted": sum(row["diagnostic_attempted"] for row in rows),
        "candidate": paired(rows, "candidate_score"),
        "retained": paired(rows, "retained_score"),
    }



def matched_replay_control(ledger, previous_index):
    """Compare independent scores on unchanged builds across rounds."""
    values = []
    for row in ledger["tasks"]:
        earlier = previous_index[row["task"]]["retained_score"]
        current = row["baseline"]
        if earlier is not None and current is not None:
            require(earlier["build"] == current["build"], "replay control requires an identical build")
            values.append(current["metrics"]["Overall"] - earlier["metrics"]["Overall"])
    return {
        "pairs": len(values),
        "mean_signed_delta": mean(values) if values else None,
        "median_absolute_delta": median(map(abs, values)) if values else None,
        "changed": sum(abs(value) > 1e-8 for value in values),
    }



def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ledger", type=Path)
    parser.add_argument("--previous", type=Path, help="Verify this round starts from the preceding retained builds")
    args = parser.parse_args()
    prior = load(args.previous)[:2] if args.previous else None
    ledger, _, digest = load(args.ledger, prior)
    result = report(ledger, digest)
    if prior is not None:
        result["same_build_repeat_control"] = matched_replay_control(ledger, prior[1])
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
