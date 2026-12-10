"""Verify frozen source bytes and deliver a fixed game trace to Godot."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent.parent
EXPECTED = {
    "original": "2eb1f39ec291027efdf584576135316e3beceb5046a90af5298ff3749648b458",
    "candidate": "e2cca5251e5e55f518cb449091bb0e00d5123072ceaa8f3acbffa4bdf485226f",
}

def checked(command):
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    if result.returncode or "SCRIPT ERROR:" in result.stderr or "SCRIPT ERROR:" in result.stdout:
        raise RuntimeError(result.stdout + result.stderr)
    return result.stdout

def digest(path):
    return sha256(path.read_bytes()).hexdigest()

def run(engine, arm):
    source = ROOT / "builds" / "rhythm-note-highway" / arm
    manifest = source / "submission.json"
    if digest(manifest) != EXPECTED[arm]:
        raise ValueError("submission manifest changed")
    files = json.loads(manifest.read_bytes())["files"]
    with TemporaryDirectory() as directory:
        project = Path(directory)
        for name, expected in files.items():
            rel = Path(name)
            path = source / "game" / rel
            if rel.is_absolute() or ".." in rel.parts or path.is_symlink() or digest(path) != expected:
                raise ValueError(f"invalid frozen file: {name}")
            out = project / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, out)
        driver = project / "_course_replay.gd"
        shutil.copyfile(Path(__file__).with_name("driver.gd"), driver)
        command = [engine, "--headless", "--path", str(project)]
        checked(command + ["--editor", "--import"])
        stdout = checked(command + ["--fixed-fps", "30", "--script", str(driver)])
        records = [json.loads(line.removeprefix("RSI_REPLAY ")) for line in stdout.splitlines() if line.startswith("RSI_REPLAY ")]
        if len(records) != 1 or records[0].get("passed") is not True:
            raise ValueError("did not observe the expected title, menu and gameplay path")
    return dict(arm=arm, build=EXPECTED[arm], trace_sha256=files["demo_outputs/title_to_play.json"], **records[0])

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="absolute path to the Godot 4.6.2 console executable")
    args = parser.parse_args()
    version = checked([args.godot, "--version"]).strip()
    if not version.startswith("4.6.2.stable."):
        raise ValueError(f"expected Godot 4.6.2 stable, got {version}")
    records = [run(args.godot, arm) for arm in EXPECTED]
    if records[0]["trace_sha256"] != records[1]["trace_sha256"]:
        raise ValueError("arms do not use identical inputs")
    print(json.dumps(dict(engine=version, arms=records), indent=2))

if __name__ == "__main__":
    main()
