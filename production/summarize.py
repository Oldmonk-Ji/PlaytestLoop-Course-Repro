"""Write a reproducible progress or final summary from this run's sealed case rows."""
from collections import Counter
from csv import DictReader
from hashlib import sha256
from pathlib import Path
from statistics import mean
import json


from deployment import SETTINGS

ROOT = SETTINGS.run_root
METRICS = ("M", "D", "V", "A", "Overall")


def scores(rows, arm):
    matched = [row for row in rows if row["baseline_Overall"] and row[f"{arm}_Overall"]]
    output = dict(n=len(matched), metrics={})
    for name in METRICS:
        before = [float(r[f"baseline_{name}"]) for r in matched]
        after = [float(r[f"{arm}_{name}"]) for r in matched]
        delta = [b-a for a,b in zip(before,after)]
        output["metrics"][name] = dict(
            baseline=mean(before) if before else None,
            arm=mean(after) if after else None,
            delta=mean(delta) if delta else None,
            wins=sum(x>1e-8 for x in delta),
            ties=sum(abs(x)<=1e-8 for x in delta),
            losses=sum(x < -1e-8 for x in delta),
        )
    return output


def produce(root=ROOT):
    table=root/"results.csv"
    locked=json.loads((root/"cohort.lock.json").read_bytes())
    state=json.loads((root/"state.json").read_bytes())
    with table.open(encoding="utf-8-sig",newline="") as stream:
        rows=list(DictReader(stream))
    expected=[entry["task"] for entry in locked["rows"]]
    assert len(expected)==100 and [row["task"] for row in rows]==expected
    assert [row["parent"] for row in rows]==[entry["submission_sha256"] for entry in locked["rows"]]
    finished=[row for row in rows if row["outcome"]!="pending"]
    report=dict(run=locked["run"],round=locked["round"],denominator=100,completed=len(finished),
                complete=state["state"]=="completed" and len(finished)==100,
                aligned_baselines=sum(bool(row["baseline_Overall"]) for row in rows),
                measured_candidates=sum(bool(row["candidate_Overall"]) for row in rows),
                measured_retained=sum(bool(row["retained_Overall"]) for row in rows),
                outcomes=dict(Counter(row["outcome"] for row in rows)),
                candidate=scores(rows,"candidate"),retained=scores(rows,"retained"),
                csv_sha256=sha256(table.read_bytes()).hexdigest())
    if state["state"]=="completed" and not report["complete"]:
        raise ValueError("coordinator completion and score table disagree")
    path=root/("final-summary.json" if report["complete"] else "progress-summary.json")
    temp=path.with_suffix(".tmp")
    temp.write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf8")
    temp.replace(path)
    return report


if __name__=="__main__":
    print(json.dumps(produce(),ensure_ascii=False))
