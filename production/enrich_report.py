"""Join the sealed case diagnoses and score provenance into the user-facing table."""
from csv import DictReader, DictWriter
from pathlib import Path
from collections import Counter
import json

from summarize import ROOT, produce


def read(path):
    return json.loads(path.read_bytes())


def runtime_reason(fault):
    if not fault:
        return ""
    location=fault.get("locations",[])
    if location:
        return fault["kind"] + " | " + " / ".join(
            f"{item['path']}:{item['line']} {item.get('error','')}".strip() for item in location
        )
    return fault["kind"] + (f" | {fault['startup']}" if fault.get("startup") else "")


def evidence_for(folder, case):
    diag=case["diagnostics"]
    parent_reason=runtime_reason(case.get("baseline_fault"))
    candidate_reason=""
    if case["candidate"] is None:
        if case["candidate_build"]:
            fault=next((d for d in diag if d.get("submission")==case["candidate_build"]),None)
            candidate_reason=runtime_reason(fault) or "candidate evidence incomplete"
        else:
            reject=next((d for d in diag if d["kind"]=="invalid_builder_output"),None)
            required=next((d for d in diag if d["kind"]=="settled_required_revision_missing"),None)
            no_op=next((d for d in diag if d["kind"]=="identical_parent_replacement"),None)
            if reject:
                candidate_reason="Builder patch rejected | "+reject["reason"]
            elif required:
                candidate_reason="Builder returned no accepted revision despite a verified fault"
            elif no_op:
                candidate_reason="Builder returned edits identical to the original"
            elif (folder/"builder/retained-parent.json").is_file():
                candidate_reason="Builder retained the original"
            elif (folder/"builder/builder-interaction-request.json").is_file():
                candidate_reason="Builder requested interaction without an accepted follow-up candidate"
            else:
                candidate_reason="No candidate was published"
    return dict(
        baseline_missing_reason=("" if case["baseline"] else parent_reason or "No valid original score"),
        candidate_missing_reason=candidate_reason,
        retained_missing_reason=("" if case["retained"] else parent_reason or "No valid retained score"),
        baseline_score_receipt=(folder/"base-score/judge/result.json").relative_to(ROOT).as_posix() if case["baseline"] else "",
        candidate_score_receipt=(folder/"child-score/judge/result.json").relative_to(ROOT).as_posix() if case["candidate"] else "",
        retained_score_receipt=((folder/("base-score" if case["retained_build"]==case["parent"] else "child-score")/"judge/result.json")
                                .relative_to(ROOT).as_posix()) if case["retained"] else "",
        playtester_feedback_delivered=(folder/"play-feedback-delivery.json").is_file(),
        case_receipt=(folder/"result.json").relative_to(ROOT).as_posix(),
    )


def main():
    summary=produce()
    with (ROOT/"results.csv").open(encoding="utf-8-sig",newline="") as stream:
        table=list(DictReader(stream))
    rows=[]
    template=dict(baseline_missing_reason="",candidate_missing_reason="",retained_missing_reason="",
                  baseline_score_receipt="",candidate_score_receipt="",retained_score_receipt="",
                  playtester_feedback_delivered="",case_receipt="")
    for row in table:
        folder=ROOT/"cases"/row["task"]
        case=folder/"result.json"
        detail=evidence_for(folder,read(case)) if case.is_file() and row["outcome"]!="pending" else template
        rows.append(dict(row,**detail))
    label="round-02-per-case.csv" if summary["complete"] else "per-case-progress.csv"
    with (ROOT/label).open("w",encoding="utf-8-sig",newline="") as out:
        writer=DictWriter(out,fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    live_requests=len(list((ROOT/"cases").glob("*/targeted-play/investigation.claim.json")))
    print(json.dumps(dict(table=label,rows=len(rows),complete=summary["complete"],completed=summary["completed"],
                          delivered=sum(row["playtester_feedback_delivered"] is True for row in rows),
                          requested=live_requests,reasons=Counter(row["candidate_missing_reason"] for row in rows
                          if row["outcome"]!="pending" and row["candidate_missing_reason"])),ensure_ascii=False))


if __name__=="__main__":
    main()
