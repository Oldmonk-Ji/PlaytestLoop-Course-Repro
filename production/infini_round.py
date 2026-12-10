from contextlib import closing
from hashlib import sha256
from pathlib import Path
import io
import json
import shlex
import subprocess
import tarfile
import time
import random
import re

from deployment import SETTINGS

SSH = ["ssh", "-T", "-o", "BatchMode=yes", "-o", "ConnectTimeout=12",
       "-o", "StrictHostKeyChecking=yes", "-o", "ClearAllForwardings=yes", SETTINGS.infini_host]
REMOTE = SETTINGS.infini_remote_root
q = shlex.quote


def command(text, *, data=None, timeout=90, allowed=(0,)):
    source = {"stdin": subprocess.DEVNULL} if data is None else {"input": data}
    call = subprocess.run(SSH+[text], capture_output=True, timeout=timeout, **source)
    if call.returncode not in allowed:
        tail = call.stderr.decode(errors="replace").splitlines()[-2:]
        raise RuntimeError(f"Infini SSH operation failed ({call.returncode}): {' '.join(tail)}")
    return call


def inspect(text, *, timeout=90, allowed=(0,)):
    # Only read-only status/receipt requests can be retried on a connection reset.
    for attempt in range(3):
        try:
            return command(text,timeout=timeout,allowed=allowed)
        except (RuntimeError, subprocess.TimeoutExpired) as error:
            if attempt==2 or (isinstance(error,RuntimeError) and "(255)" not in str(error)):
                raise
            time.sleep(2+attempt+random.random())


def digest(data):
    return sha256(data).hexdigest()


def deploy(root):
    files = {name:(root/name).read_bytes() for name in ("record.sh", "record_all.py")}
    files["record.sh"] = files["record.sh"].replace(b"\r\n", b"\n")
    files["seccomp_profile.py"] = (root / "seccomp_profile.py").read_bytes()
    manifest = "".join(f"{digest(data)}  {name}\n" for name,data in files.items()).encode()
    check = command("test -d "+q(REMOTE),allowed=(0,1)).returncode
    if check == 1:
        command(f"umask 077 && mkdir -- {q(REMOTE)} && ln -s {q(SETTINGS.infini_existing_tools)} {q(REMOTE+'/execution')}")
        for name,data in files.items():
            command("umask 077 && cat > "+q(f"{REMOTE}/{name}"),data=data)
        command("umask 077 && cat > "+q(REMOTE+"/adapter.sha256"),data=manifest)
    match = command("cat "+q(REMOTE+"/adapter.sha256")).stdout
    if match != manifest:
        raise RuntimeError("Infini deployment belongs to a different adapter")
    command("cd "+q(REMOTE)+" && sha256sum -c adapter.sha256 && test -d execution/tools && test -x "+q(SETTINGS.infini_runtime+"/ffmpeg-static/ffmpeg")+" && test -x /usr/bin/bwrap && test -x /usr/bin/systemd-run")
    return digest(manifest)


def pack(parent, spec, files):
    mem = io.BytesIO()
    with tarfile.open(fileobj=mem,mode="w") as archive:
        archive.add(parent/"submission.json",arcname="submission.json",recursive=False)
        for name,checksum in files.items():
            path=parent/"game"/name
            if path.is_symlink() or not path.resolve().is_relative_to((parent/"game").resolve()):
                raise ValueError("unsafe game package path")
            if digest(path.read_bytes()) != checksum:
                raise ValueError("game package changed")
            archive.add(path,arcname="game/"+name,recursive=False)
    payload={"input/carrier.tar":mem.getvalue(),"input/lane.json":spec}
    payload["inputs.sha256"]="".join(f"{digest(data)}  {name}\n" for name,data in payload.items()).encode()
    target=io.BytesIO()
    with tarfile.open(fileobj=target,mode="w") as archive:
        for name,data in payload.items():
            item=tarfile.TarInfo(name)
            item.size=len(data)
            archive.addfile(item,io.BytesIO(data))
    return target.getvalue()


def fetch_bundle(job, results, clips):
    wanted={}
    for clip in clips:
        name=Path(clip["trace"]).stem
        wanted[name+"/replay.mp4"]=clip["video_sha256"]
        wanted[name+"/input.json"]=clip["input_sha256"]
    missing={}
    for name,expected in wanted.items():
        path=results/name
        if not path.exists():
            missing[name]=expected
        elif digest(path.read_bytes())!=expected:
            raise ValueError("local sealed replay contains conflicting bytes")
    if not missing:
        return
    request="cd "+q(job+"/result")+" && tar -cf - -- "+" ".join(q(n) for n in missing)
    data=inspect(request,timeout=210).stdout
    with tarfile.open(fileobj=io.BytesIO(data),mode="r:") as archive:
        members=archive.getmembers()
        if len(members)!=len(missing) or {m.name for m in members}!=set(missing) or not all(m.isfile() for m in members):
            raise ValueError("sealed replay bundle members differ")
        parsed={member.name:archive.extractfile(member).read() for member in members}
        if any(digest(body)!=missing[name] for name,body in parsed.items()):
            raise ValueError("sealed replay bundle checksum mismatch")
    for name,body in parsed.items():
        dest=results/name
        dest.parent.mkdir(parents=True,exist_ok=True)
        temp=dest.with_suffix(".part")
        temp.write_bytes(body)
        temp.replace(dest)


def transition(verify, perform):
    """Resolve side-effect timeouts from durable state before trying again."""
    for i in range(4):
        if verify():
            return
        try:
            perform()
        except (RuntimeError,subprocess.TimeoutExpired) as exc:
            if isinstance(exc,RuntimeError) and "(255)" not in str(exc):
                if verify(): return
                raise
        if verify():
            return
        time.sleep(2+i+random.random())
    raise RuntimeError("Infini transition did not reach its durable state")



def runtime_location(snippet, errors, files):
    lines=re.sub(r"\x1b\[[0-9;]*m","",snippet).splitlines()
    if len(lines)!=2 or lines[0] not in errors:
        return None
    match=re.fullmatch(r"\s+at: [^\r\n]+ \(res://([A-Za-z0-9_/-]+\.gd):([1-9][0-9]*)\)",lines[1])
    if not match or match[1] not in files:
        return None
    return dict(path=match[1],line=int(match[2]),source_sha256=files[match[1]],error=lines[0][:320])



def record(row,parent,place,label,lane,R,StartupParseError,parse_locations):
    version=R.digest(parent/"submission.json")
    files=R.read(parent/"submission.json")["files"]
    if place.name=="incoming" and version!=row["submission_sha256"]:
        raise ValueError("incorrect original build")
    common=dict(task=row["task"],submission=version,traces=row["traces"])
    place.mkdir(parents=True,exist_ok=True)
    job=REMOTE+"/"+label
    claim=place/"infini-claim.json"
    saved=R.read(claim) if claim.exists() else dict(common,lane=lane,job=job)
    if saved!=dict(common,lane=saved["lane"],job=job):
        raise ValueError("recording ownership differs")
    R.bind(claim,saved)
    spec=json.dumps(dict(common,lane=saved["lane"]),sort_keys=True).encode()
    results=place/"recordings/replay"
    prior=results/"result.json"
    if prior.is_file():
        clips=R.read(prior)["replays"]
        if {c["trace"]:c["trace_sha256"] for c in clips}!=row["traces"]:
            raise ValueError("retained replay traces differ")
        for c in clips:
            if R.digest(results/Path(c["trace"]).stem/"replay.mp4")!=c["video_sha256"]:
                raise ValueError("retained replay changed")
        return results.parent,None
    def exists(name):
        return inspect("test -e "+q(job+"/"+name),allowed=(0,1)).returncode==0

    if not exists("launched"):
        blob=pack(parent,spec,files)
        expected=digest(blob)
        existing=inspect("test -d "+q(job),allowed=(0,1)).returncode==0
        if not existing:
            transition(lambda: inspect("test -d "+q(job),allowed=(0,1)).returncode==0,
                       lambda: command("umask 077 && mkdir -- "+q(job)))
        if not exists("payload.tar"):
            pending=job+"/payload."+expected+".tmp"
            def upload():
                command("umask 077 && cat > "+q(pending),data=blob)
                command(f"test $(sha256sum {q(pending)} | cut -d' ' -f1) = {expected} && "
                        f"test ! -e {q(job+'/launched')} && ln -- {q(pending)} {q(job+'/payload.tar')}")
            transition(lambda: exists("payload.tar"),upload)
        check=inspect("sha256sum -- "+q(job+"/payload.tar")).stdout.split()[0].decode()
        if check!=expected:
            raise ValueError("unlaunched staging payload differs; leave original job untouched")
        cwd=f"cd {q(job)} && "
        prep=lambda: inspect(cwd+"test ! -e launched && sha256sum -c inputs.sha256",allowed=(0,1)).returncode==0
        transition(prep,lambda: command(cwd+"test ! -e launched && tar -xf payload.tar && sha256sum -c inputs.sha256"))
        run=(f"systemd-run --user --scope --quiet -p MemoryMax=3G -p MemorySwapMax=0 -p TasksMax=256 "
             f"-p CPUQuota=200% -- bash {q(REMOTE+'/record.sh')} {q(job)} {q(REMOTE)} "
             f"{q(SETTINGS.infini_runtime)} {SETTINGS.infini_first_cpu}")
        run+='; rc=$?; echo "$rc" > process.tmp; mv process.tmp process.exit'
        transition(lambda: exists("launched"),lambda: command(
            cwd+f"mkdir launched && (nohup sh -c {q(run)} </dev/null > coordinator.log 2>&1 &)",timeout=25))
    if inspect(f"test -d {q(job+'/launched')} && cat {q(job+'/input/lane.json')}").stdout!=spec:
        raise ValueError("persisted launch belongs to another recording")
    marker=q(job+"/process.exit")
    wait=f"for k in $(seq 1 90); do if test -f {marker}; then cat {marker}; exit 0; fi; sleep 5; done; exit 76"
    result=inspect(wait,allowed=(0,76),timeout=480)
    if result.returncode!=0:
        raise RuntimeError("Infini recording is still unsealed; original claim retained")
    if result.stdout.strip()!=b"0":
        tail=command(f"tail -8 {q(job+'/worker.log')} {q(job+'/coordinator.log')}",allowed=(0,1)).stdout
        (place/"remote-failure.log").write_bytes(tail)
        raise RuntimeError("Infini recording exited without a sealed evidence receipt")
    sealed=json.loads(inspect("cat "+q(job+"/result/replay-receipt.json")).stdout)
    if sealed["submission"]!=version or sealed["task"]!=row["task"]:
        raise ValueError("sealed replay belongs to a different version")
    sandbox=json.loads(inspect("cat "+q(job+"/result/sandbox.json")).stdout)
    if sandbox!=dict(seccomp=2,caps=0,nonewprivs=True,network=["lo"]):
        raise ValueError("recording isolation verification failed")
    R.bind(place/"sandbox.json",sandbox)
    R.bind(place/"replay-receipt.json",sealed)
    failed_clips=[clip for clip in sealed["traces"] if clip.get("errors")]
    if sealed.get("failed_stage")=="import" or failed_clips:
        notes=inspect("cat "+q(job+"/result/import.log")).stdout
        for clip in sealed["traces"]:
            notes+=("\n"+"\n".join(clip["errors"])).encode()
        proof=dict(submission=version,replay_sha256=R.digest(place/"replay-receipt.json"),
                   startup_stage=sealed.get("failed_stage"),parse_error_locations=parse_locations(notes,files))
        R.bind(place/"candidate-runtime-failure.json",proof)
        if proof["startup_stage"] and proof["parse_error_locations"]:
            raise StartupParseError(place,proof)
        locations=[]
        for clip in failed_clips:
            name=Path(clip["trace"]).stem
            grep="grep -m 1 -A 1 'SCRIPT ERROR:' "+q(job+"/result/"+name+"/godot.log")
            excerpt=inspect(grep,allowed=(0,1)).stdout.decode("utf8",errors="replace")
            location=runtime_location(excerpt,clip["errors"],files)
            if location is not None and location not in locations:
                locations.append(location)
        R.bind(place/"runtime-error-v2.json",dict(submission=version,replay_sha256=proof["replay_sha256"],
               locations=locations,kind="trace_runtime_failure" if failed_clips else "unlocated_import_failure"))
        raise R.CandidateReplayError("sealed game runtime error")
    clips,errors=R.replay_clips(sealed,row)
    assert not errors
    fetch_bundle(job,results,clips)
    R.bind(prior,dict(status="passed",replays=clips))
    return results.parent,None
