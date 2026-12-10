from pathlib import Path
import json
import os
import subprocess
import tarfile

from gamecraft_bench.verifier import replay
import hashlib


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    out = Path("/out")
    security = dict(line.split(":", 1) for line in Path("/proc/self/status").read_text().splitlines() if ":" in line)
    assert security["NoNewPrivs"].strip() == "1" and security["Seccomp"].strip() == "2"
    assert int(security["CapEff"].strip(), 16) == 0
    assert not Path("/run/user").exists() and not Path("/run/docker.sock").exists()
    interfaces = {line.split(":")[0].strip() for line in Path("/proc/net/dev").read_text().splitlines()[2:]}
    assert interfaces == {"lo"} and not Path("/dev/nvidiactl").exists()
    assert not any(os.environ.get(key) for key in ("DISPLAY", "WAYLAND_DISPLAY", "SSH_AUTH_SOCK"))
    (out / "sandbox.json").write_text(json.dumps(dict(seccomp=2, caps=0, nonewprivs=True, network=["lo"])))
    socket_dir = Path("/tmp/.X11-unix")
    socket_dir.mkdir()
    socket_dir.chmod(0o1777)
    spec = json.loads(Path("/input/lane.json").read_bytes())
    root = Path("/tmp/job")
    with tarfile.open("/input/carrier.tar") as archive:
        for member in archive.getmembers():
            assert member.isfile() and not Path(member.name).is_absolute() and ".." not in Path(member.name).parts
        archive.extractall(root, filter="data")
    game = root / "game"
    manifest = root / "submission.json"
    assert digest(manifest) == spec["submission"]
    files = json.loads(manifest.read_bytes())["files"]
    for name, checksum in files.items():
        assert digest(game/name) == checksum
    os.environ["XDG_DATA_HOME"] = "/tmp/import-data"
    with (out / "import.log").open("wb") as log:
        imported = subprocess.run(["/gd/Godot", "--headless", "--import", "--audio-driver", "Dummy",
                                   "--path", str(game)], timeout=120, stdout=log, stderr=subprocess.STDOUT)
    record = dict(task=spec["task"], submission=spec["submission"], traces=[])
    if imported.returncode or "SCRIPT ERROR:" in (out / "import.log").read_text(errors="replace"):
        record["failed_stage"] = "import"
    else:
        dispatch = replay._post_event
        for i, (name, checksum) in enumerate(sorted(spec["traces"].items())):
            trace = game / "demo_outputs" / name
            assert trace.name == name and digest(trace) == checksum
            expected = json.loads(trace.read_bytes())["events"]
            actions = []
            def audit(event, env, *, window_id):
                assert env["DISPLAY"].startswith(":") and window_id
                dispatch(event, env, window_id=window_id)
                actions.append(dict(event=event, window=window_id, display=env["DISPLAY"]))
            replay._post_event = audit
            os.environ["XDG_DATA_HOME"] = f"/tmp/trace-{i}"
            folder = out / trace.stem
            folder.mkdir()
            video = folder / "replay.mp4"
            receipt = replay.replay_trace(project_dir=game, trace_path=trace, output_mp4=video,
                                          log_dir=folder, godot_bin="/gd/Godot")
            assert [a["event"] for a in actions] == expected and len({a["window"] for a in actions}) == 1
            evidence = folder / "input.json"
            evidence.write_text(json.dumps(actions))
            errors = [entry for entry in (folder/"godot.log").read_text(errors="replace").splitlines()
                      if "SCRIPT ERROR:" in entry]
            verified = subprocess.run(["/ffmpeg/ffmpeg", "-v", "error", "-xerror", "-threads", "1",
                                       "-i", str(video), "-f", "null", "-"], timeout=90).returncode == 0
            record["traces"].append(dict(trace=name, trace_sha256=checksum, video_sha256=digest(video),
                                         exit=receipt.godot_returncode, errors=errors, decoded=verified,
                                         input_sha256=digest(evidence)))
    temp = out / "receipt.tmp"
    temp.write_text(json.dumps(record))
    temp.replace(out / "replay-receipt.json")


if __name__ == "__main__":
    main()
