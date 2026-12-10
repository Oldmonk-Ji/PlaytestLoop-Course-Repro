"""Verify newly recorded score inputs against the fresh one-round case receipts."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import json

from summarize import ROOT, produce


def read(path):
    return json.loads(path.read_bytes())


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def verify_case(item):
    task=item["task"]
    case=ROOT/"cases"/task
    path=case/"result.json"
    if not path.is_file():
        return None
    result=read(path)
    assert result["task"]==task and result["parent"]==item["submission_sha256"]
    assert result["retained"] in (result["baseline"],result["candidate"])
    arms={}
    for arm,replay_name,score_name,version in (
        ("baseline","incoming","base-score",result["parent"]),
        ("candidate","outgoing","child-score",result["candidate_build"]),
    ):
        score=result[arm]
        if not score:
            continue
        place=case/score_name
        score_path=place/"judge/result.json"
        assert digest(score_path)==score["score_sha256"]
        raw=read(score_path)
        assert raw["status"]=="scored" and raw["task"]==task
        assert raw["submission_sha256"]==score["build"]==version
        assert raw["rubric_git_sha256"]==item["rubric_sha256"]
        assert raw["metrics_100"]==score["metrics"] and raw["reward"]==score["reward"]
        run=case/replay_name
        clips=read(run/"recordings/replay/result.json")["replays"]
        assert {t["trace"]:t["trace_sha256"] for t in clips}==item["traces"]
        assert set(raw["demos"])=={Path(name).stem for name in item["traces"]}
        assert read(run/"replay-receipt.json")["submission"]==version
        for clip in clips:
            name=Path(clip["trace"]).stem
            folder=run/"recordings/replay"/name
            demo=raw["demos"][name]
            assert digest(folder/"replay.mp4")==clip["video_sha256"]==demo["video_sha256"]
            assert digest(folder/"input.json")==clip["input_sha256"]
            for i,sha in enumerate(demo["frame_sha256"]):
                assert digest(place/"frames"/name/f"frame_{i:04d}.png")==sha
            assert len(demo["frame_sha256"])==demo["frame_count"]>0
        arms[arm]=raw
    if len(arms)==2:
        a,b=arms.values()
        for k in ("model","auth","benchmark","rubric_git_sha256","formula"):
            assert a[k]==b[k]
    return (result, len(arms))


def audit():
    locked=read(ROOT/"cohort.lock.json")
    with ThreadPoolExecutor(max_workers=4) as pool:
        checked=[entry for entry in pool.map(verify_case,locked["rows"]) if entry is not None]
    summary=produce()
    receipt=dict(run=locked["run"],completed_cases_verified=len(checked),
                 scores_verified=sum(arms for _,arms in checked),
                 complete=summary["complete"] and len(checked)==100,
                 summary=summary)
    path=ROOT/("final-verification.json" if receipt["complete"] else "progress-verification.json")
    temp=path.with_suffix(".tmp")
    temp.write_text(json.dumps(receipt,indent=2)+"\n",encoding="utf8")
    temp.replace(path)
    return receipt


if __name__=="__main__":
    print(json.dumps(audit()))
