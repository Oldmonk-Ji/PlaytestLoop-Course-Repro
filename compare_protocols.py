"""Compare two-round retained-score changes and the shared task subset."""
import argparse
import json
from math import isfinite
from pathlib import Path
from statistics import mean

from verify import fingerprint, load, matched_replay_control, require

FORMAL_PLAN = "d6da02f86d0326202afb42a771dedaecb98c02514f75702093c1f2e227ed6e0c"


def read_formal(path):
    report = json.loads(Path(path).read_bytes())
    plan = report["plan_sha256"]
    require(plan == FORMAL_PLAN, "wrong formal cohort")
    items = report["tasks"]
    tasks = {row["task"]: row for row in items}
    require(report["cohort_size"] == len(items) == len(tasks) == 25, "invalid 25-task denominator")
    require(sum(row["split"] == "train" for row in items) == 19 and
            sum(row["split"] == "heldout" for row in items) == 6, "invalid 25-task split")
    for row in items:
        require(len(row["rounds"]) == 2, "two formal rounds required")
        for arm in row["rounds"]:
            require(fingerprint(arm["parent"]), "missing formal incoming build")
            if arm["total"] is not None:
                require(type(arm["total"]) in (float, int) and isfinite(arm["total"]) and 0 <= arm["total"] <= 100,
                        "invalid formal task score")
                require(all(fingerprint(arm[field]) for field in ("retained", "score_sha256", "rubric_sha256")),
                        "missing scored formal receipt")
    return tasks


def deltas(rows):
    changes = [right - left for left, right in rows]
    require(bool(changes), "no matched scores")
    return dict(pairs=len(rows), before=mean(x[0] for x in rows), after=mean(x[1] for x in rows), delta=mean(changes))


def coupled_scores(task):
    return tuple(x["total"] for x in task["rounds"])


def retained_scores(old, new, task):
    left, right = old[task]["retained_score"], new[task]["retained_score"]
    return (left["metrics"]["Overall"] if left is not None else None,
            right["metrics"]["Overall"] if right is not None else None)


def both(pair):
    return all(score is not None for score in pair)


def compare(formal, first, second):
    left_run, left = first
    right_run, right = second
    require(set(formal) <= set(left) == set(right), "unexpected cohort membership")
    across_small = {task: coupled_scores(case) for task, case in formal.items()}
    across_large = {task: retained_scores(left, right, task) for task in right}
    same_ids = sorted(task for task in formal if both(across_small[task]) and both(across_large[task]))
    basic = dict(
        formal_25=deltas([p for p in across_small.values() if both(p)]),
        frozen_100=deltas([p for p in across_large.values() if both(p)]),
        common_case_ids=same_ids,
        formal_25_on_common=deltas([across_small[task] for task in same_ids]),
        frozen_100_on_common=deltas([across_large[task] for task in same_ids]),
        frozen_100_repeat_control=matched_replay_control(right_run, left),
        different_formal_first_parent=sum(formal[task]["rounds"][0]["parent"] != left[task]["parent"]
                                          for task in formal),
        design="descriptive cross-protocol comparison; cohort size was not independently varied",
    )
    return dict(frozen_cohort=left_run["cohort_sha256"], **basic)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("formal", type=Path)
    parser.add_argument("first", type=Path)
    parser.add_argument("second", type=Path)
    args = parser.parse_args()
    previous = load(args.first)[:2]
    later = load(args.second, previous)[:2]
    print(json.dumps(compare(read_formal(args.formal), previous, later), indent=2))


if __name__ == "__main__":
    main()
