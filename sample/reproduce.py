"""Regenerate one archived Builder candidate and audit sealed judge arithmetic.

The archived model decision is replayed; this does not call a new Builder or
judge. Use this to check artifact provenance and scoring math offline.
"""
import hashlib
import json
import argparse
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent.parent
TASK = "cardgame-autobattler"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def score(arm, manifest_hash):
    result = json.loads((ROOT / "sample" / f"{arm}-judge-result.json").read_text(encoding="utf-8"))
    rubric_path = ROOT / "frozen100-final" / "tasks" / TASK / "rubric.json"
    rubric = json.loads(rubric_path.read_text(encoding="utf-8"))
    lock = json.loads((ROOT / "frozen100-final" / "cohort.lock.json").read_text(encoding="utf-8"))
    row = next(item for item in lock["rows"] if item["task"] == TASK)
    assert result["task"] == TASK and result["submission_sha256"] == manifest_hash
    assert result["rubric_git_sha256"] == row["rubric_sha256"]
    assert result["formula"] == rubric["score_formula"] and result["status"] == "scored"
    values = {}
    rubric_items = {item["id"]: item for item in rubric["requirements"]}
    expected_ids = set(rubric_items)
    assert {item["id"] for item in result["requirements"]} == expected_ids
    for item in result["requirements"]:
        assert item["agg"] == rubric_items[item["id"]]["agg"] and item["per_demo"]
        if item["agg"] == "max":
            value = max(item["per_demo"].values())
        elif item["agg"] == "mean":
            value = sum(item["per_demo"].values()) / len(item["per_demo"])
        else:
            raise ValueError(f"unknown aggregation: {item['agg']}")
        assert abs(value - item["aggregated"]) < 1e-10
        values[item["id"]] = value
    dimensions = {}
    for label, ids in (("M", ("M1", "M2", "M3")),
                       ("D", ("D1", "D2", "D3", "D4")),
                       ("V", ("V1", "V2", "V3")),
                       ("A", ("A1", "A2", "A3", "A4"))):
        dimensions[label] = 100 * sum(values[key] for key in ids) / len(ids)
        assert abs(dimensions[label] - result["metrics_100"][label]) < 1e-8
    overall = .15 * dimensions["M"] + .35 * dimensions["D"] + .15 * dimensions["V"] + .35 * dimensions["A"]
    assert abs(overall - result["metrics_100"]["Overall"]) < 1e-8
    assert abs(overall / 100 - result["reward"]) < 1e-8
    return overall


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="optional Godot 4.6.2 executable for candidate import and launch")
    args = parser.parse_args()
    source = ROOT / "frozen100-final" / "builds" / TASK
    response = json.loads((ROOT / "sample" / "builder-response.json").read_text(encoding="utf-8"))
    assert response["parent"] == digest(source / "submission.json")
    assert len(response["edits"]) == 1
    edit = response["edits"][0]
    assert edit["path"] == "Main.gd" and (edit["first"], edit["last"]) == (473, 475)
    with TemporaryDirectory() as directory:
        candidate = Path(directory) / "candidate"
        shutil.copytree(source / "game", candidate / "game")
        script = candidate / "game" / "Main.gd"
        lines = script.read_text(encoding="utf-8").splitlines(keepends=True)
        assert lines[472:475] == [
            '\telif state == "battle":\n',
            '\t\tif battle_done and continue_btn_rect.has_point(pos):\n',
            '\t\t\tpass\n',
        ]
        new = "".join(lines[:472]) + edit["new"] + "\n" + "".join(lines[475:])
        script.write_bytes(new.replace("\n", "\r\n").encode("utf-8"))
        manifest = ROOT / "sample" / "candidate-submission.json"
        files = json.loads(manifest.read_text(encoding="utf-8"))["files"]
        for name, expected in files.items():
            assert digest(candidate / "game" / name) == expected, name
        if args.godot:
            for extra in (("--editor", "--import"), ("--quit-after", "5")):
                completed = subprocess.run(
                    [args.godot, "--headless", "--path", str(candidate / "game"), *extra],
                    capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
                if completed.returncode or "SCRIPT ERROR:" in completed.stdout + completed.stderr:
                    raise RuntimeError(completed.stdout + completed.stderr)
        original_score = score("baseline", digest(source / "submission.json"))
        candidate_score = score("candidate", digest(manifest))
    print(json.dumps({"task": TASK, "archived_builder_patch_reproduced": True,
                      "original_score": original_score, "candidate_score": candidate_score,
                      "difference": candidate_score - original_score,
                      "godot_checked": bool(args.godot)}, indent=2))


if __name__ == "__main__":
    main()
