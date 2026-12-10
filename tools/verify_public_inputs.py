"""Verify every published original build, trace and rubric against cohort lock."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "frozen100-final"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    lock = json.loads((ROOT / "cohort.lock.json").read_text(encoding="utf-8"))
    if len(lock["rows"]) != 100 or len({r["task"] for r in lock["rows"]}) != 100:
        raise ValueError("cohort is not 100 unique tasks")
    for row in lock["rows"]:
        task = row["task"]
        source = ROOT / "builds" / task
        manifest = source / "submission.json"
        if digest(manifest) != row["submission_sha256"]:
            raise ValueError(f"{task}: original manifest mismatch")
        files = json.loads(manifest.read_text(encoding="utf-8"))["files"]
        for name, expected in files.items():
            relative = Path(name)
            if relative.is_absolute() or ".." in relative.parts:
                raise ValueError(f"{task}: unsafe path")
            path = source / "game" / relative
            if path.is_symlink() or digest(path) != expected:
                raise ValueError(f"{task}: {name} mismatch")
        for name, expected in row["traces"].items():
            if files.get("demo_outputs/" + name) != expected:
                raise ValueError(f"{task}: trace mismatch {name}")
        rubric = ROOT / "tasks" / task / "rubric.json"
        if hashlib.sha256(rubric.read_bytes().replace(b"\r\n", b"\n")).hexdigest() != row["rubric_sha256"]:
            raise ValueError(f"{task}: rubric mismatch")
        if not (ROOT / "tasks" / task / "instruction.md").is_file():
            raise ValueError(f"{task}: missing instruction")
    print("verified 100/100 original builds, frozen traces, rubrics and instructions")


if __name__ == "__main__":
    main()
