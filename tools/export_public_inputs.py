"""One-time, hash-checked export from the frozen local benchmark archives.

This utility is for the project maintainers. Graders use the exported files and
verify_public_inputs.py; no private archive path is needed after checkout.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--lock", type=Path, required=True)
    parser.add_argument("--inputs", type=Path, required=True)
    parser.add_argument("--benchmark", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    lock = json.loads(args.lock.read_text(encoding="utf-8"))
    target = args.output
    if target.exists():
        raise FileExistsError(target)
    for row in lock["rows"]:
        task = row["task"]
        source = args.inputs / task
        manifest = source / "submission.json"
        if digest(manifest) != row["submission_sha256"]:
            raise ValueError(f"{task}: original manifest mismatch")
        files = json.loads(manifest.read_text(encoding="utf-8"))["files"]
        for name, expected in files.items():
            relative = Path(name)
            if relative.is_absolute() or ".." in relative.parts:
                raise ValueError(f"{task}: unsafe path")
            original = source / "game" / relative
            if original.is_symlink() or digest(original) != expected:
                raise ValueError(f"{task}: {name} mismatch")
            destination = target / "builds" / task / "game" / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(original, destination)
        output_manifest = target / "builds" / task / "submission.json"
        shutil.copyfile(manifest, output_manifest)
        for name, expected in row["traces"].items():
            if files.get("demo_outputs/" + name) != expected:
                raise ValueError(f"{task}: trace mismatch {name}")
        rubric = args.benchmark / "tasks" / task / "tests" / "rubric.json"
        if hashlib.sha256(rubric.read_bytes().replace(b"\r\n", b"\n")).hexdigest() != row["rubric_sha256"]:
            raise ValueError(f"{task}: rubric mismatch")
        for src, name in ((rubric, "rubric.json"),
                          (args.benchmark / "tasks" / task / "instruction.md", "instruction.md")):
            destination = target / "tasks" / task / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, destination)
    shutil.copyfile(args.lock, target / "cohort.lock.json")
    shutil.copyfile(args.benchmark / "LICENSE", target / "GAMECRAFT-BENCH-LICENSE")
    print(f"exported {len(lock['rows'])} frozen originals and rubrics to {target}")


if __name__ == "__main__":
    main()
