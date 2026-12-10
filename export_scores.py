"""Export the allowed score and provenance fields from a locally verified production round."""
import argparse
from hashlib import sha256
import json
from pathlib import Path


def read(path):
    return json.loads(path.read_bytes())


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def receipt(score):
    if score is None:
        return None
    return dict(build=score["build"], metrics=score["metrics"], receipt_sha256=score["score_sha256"])


def export(run, output):
    verification = read(run / "final-verification.json")
    lock = read(run / "cohort.lock.json")
    state = read(run / "state.json")
    if (not verification["complete"] or verification["completed_cases_verified"] != 100
            or state["state"] != "completed" or state["completed"] != 100
            or verification["summary"]["csv_sha256"] != digest(run / "results.csv")
            or not verification["run"] == lock["run"] == state["run"]):
        raise ValueError("the production round is not completely verified")
    tasks = []
    for row in lock["rows"]:
        folder = run / "cases" / row["task"]
        result_path = folder / "result.json"
        result = read(result_path)
        if result["task"] != row["task"] or result["parent"] != row["submission_sha256"]:
            raise ValueError(f"case binding differs for {row['task']}")
        tasks.append(dict(
            task=row["task"], original=row.get("original_submission_sha256", row["submission_sha256"]),
            parent=row["submission_sha256"], candidate=result["candidate_build"],
            retained=result["retained_build"], case_sha256=digest(result_path),
            rubric_sha256=row["rubric_sha256"], traces=row["traces"],
            baseline=receipt(result["baseline"]), candidate_score=receipt(result["candidate"]),
            retained_score=receipt(result["retained"]),
            diagnostic_requested=(folder / "targeted-play/investigation.claim.json").is_file(),
            diagnostic_attempted=(folder / "targeted-play/live-coverage.json").is_file(),
        ))
    ledger = dict(run=lock["run"], round=state["round"], complete=True, denominator=100,
                  cohort_sha256=lock["original_selection"], verification_sha256=digest(run/"final-verification.json"),
                  tasks=tasks)
    output.write_text(json.dumps(ledger, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    parser.add_argument("output", type=Path)
    options = parser.parse_args()
    export(options.run, options.output)
