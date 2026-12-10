from concurrent.futures import ThreadPoolExecutor, wait, FIRST_COMPLETED
from contextlib import closing
from pathlib import Path
from threading import Event, Lock, RLock
import csv
import hashlib
import json
import os
import re
import sys
import time
import traceback

from deployment import SETTINGS
from infini_round import deploy, record

HOME = Path(__file__).resolve().parent
ROOT = SETTINGS.run_root
ROUTE = SETTINGS.route_code
sys.path.insert(0, str(SETTINGS.short_code))
import short_run as short
from startup_failure import StartupParseError, parse_locations
sys.path.insert(0,str(ROUTE))
from four_slot_entry import Materials, seeta_inputs

b,R=short.formal,short.runner
BATCH="frozen100-r2-20261210-v1"
ROUND_NUMBER=2
PRIOR = SETTINGS.previous_run
FREEZE="a99bdbfa363a6b9e9991e57430750526ca53dc4983128afea2cbbdfb689d6a9b"
SLOTS=4
METRICS=("M","D","V","A","Overall")
R.RUN=ROOT
R.WORK = SETTINGS.stage_root
R.REMOTE = SETTINGS.seeta_remote_root
b.ROOT=ROOT
b.OUTER_ROUNDS=1
short.NEW_LEDGER=ROOT/"budget.sqlite3"
stop=Event()
model=RLock()
judge=Lock()
statuses=Lock()
active={}


def status(stage,task=None,**extra):
    with statuses:
        if task is not None:
            active[task]=stage
        view=dict(run=BATCH,pid=os.getpid(),round=ROUND_NUMBER,denominator=100,
                  completed=len(list(ROOT.glob("cases/*/result.json"))),
                  active={k:v for k,v in active.items() if v!="sealed"},
                  state=stage,updated=time.time(),**extra)
        R.write(ROOT/"state.json",view)
        if task is not None:
            print(f"{task} {stage} {view['completed']}/100",flush=True)


def guard_pending():
    with model:
        short.check_pending()


PATCH_REJECTIONS=frozenset((
    "invalid patch envelope","expected edit list","invalid edit","path outside editable parent files",
    "edit must uniquely match local parent context","patch exceeds local edit scope",
    "invalid script or forbidden capability","undeclared resource",
))


def patch_guard(apply):
    def guarded(*args,**kwargs):
        try:
            return apply(*args,**kwargs)
        except ValueError as exc:
            if str(exc) not in PATCH_REJECTIONS:
                raise
            raise R.RejectedBuilderOutput(str(exc)) from exc
    return guarded


def install(ctx):
    original_reply,original_play=b.builder_reply,b.focused_play
    original_healthy=b.healthy_replay
    _,_,_,Connection,transport,_,_=ctx

    ctx[-1].apply_patch=patch_guard(ctx[-1].apply_patch)
    def locked_reply(old,normalize,progression,row,parent,feedback,place,guard,key,plans,diagnostics):
        with model:
            if stop.is_set(): raise RuntimeError("paid stage paused at batch boundary")
            before=len(diagnostics)
            result=original_reply(old,normalize,progression,row,parent,feedback,place,guard,key,plans,diagnostics)
            rejected=[item for item in diagnostics[before:]
                      if item["kind"]=="invalid_builder_output" and item["reason"] in PATCH_REJECTIONS]
            if rejected:
                guard_pending()
                if result is not None or (place/"candidate/submission.json").exists():
                    raise ValueError("rejected patch must not have published a candidate")
                receipt=b.model_delivery(place,feedback["benchmark_strategy"],feedback.get("benchmark_interaction"))
                raw=place/"response.json"
                claim=R.read(place/"request.claim.json")
                if receipt["parent"]!=claim["parent"] or R.read(raw)["parent"]!=claim["parent"]:
                    raise ValueError("rejected patch receipt does not bind to the frozen original")
                R.bind(place/"isolated-patch-rejection.json",dict(task=row["task"],parent=claim["parent"],
                       request_sha256=receipt["request_sha256"],response_sha256=R.digest(raw),reason=rejected[0]["reason"]))
            return result

    def locked_play(_conn,_fs,ctx,row,parent,replay,place,plans,guard,key,issue,strategy):
        with model, closing(Connection()) as conn, conn.open_sftp() as fs:
            if stop.is_set(): raise RuntimeError("paid stage paused at batch boundary")
            remote=seeta_inputs(conn,fs,transport,row,parent,Materials(
                row["task"],R.digest(parent/"submission.json"),replay[0].parent))
            return original_play(conn,fs,ctx,row,parent,(replay[0],remote),place,plans,guard,key,issue,strategy)

    def diagnosed(conn,fs,transport,row,parent,place,label):
        playback,fault=original_healthy(conn,fs,transport,row,parent,place,label)
        detail=place/"runtime-error-v2.json"
        if fault and detail.is_file():
            info=R.read(detail)
            if info["submission"]!=fault["submission"] or info["replay_sha256"]!=R.digest(place/"replay-receipt.json"):
                raise ValueError("runtime location refers to a different recording")
            fault=dict(fault,kind=info["kind"],locations=info["locations"],runtime_evidence_sha256=R.digest(detail))
        return playback,fault

    b.healthy_replay=diagnosed
    b.first.check_pending=guard_pending
    b.builder_reply=locked_reply
    b.focused_play=locked_play
    R.marker=status


def carried_parent(task, original, archive, previous=PRIOR):
    case = previous/"cases"/task
    row = R.read(case/"result.json")
    if row["task"] != task or row["parent"] != original:
        raise ValueError(f"previous round parent differs for {task}")
    version = row["retained_build"]
    if version == original:
        return archive/"inputs"/task,version
    candidates = [case/name/"candidate" for name in ("builder","post-interaction-builder","corrective-builder")]
    matches = [path for path in candidates if (path/"submission.json").is_file()
               and R.digest(path/"submission.json") == version]
    score=case/"child-score/judge/result.json"
    if (len(matches)!=1 or not row["retained"] or row["retained"]["build"]!=version
            or R.digest(score)!=row["retained"]["score_sha256"] or row["outcome"]!="retained_verified_candidate"):
        raise ValueError(f"previous round retained build is unverified for {task}")
    return matches[0],version


def preflight(ctx):
    progression,targeted,_,Connection,transport,_,old=ctx
    _, cli, plans, _ = R.preflight(ctx)
    source=R.ARCHIVE/"selection.json"
    if R.digest(source)!=FREEZE:
        raise ValueError("original 100-topic freeze changed")
    locked=R.read(source)
    if len(locked)!=100 or len({x["task"] for x in locked})!=100:
        raise ValueError("original denominator changed")
    split=R.ARCHIVE.parent/"patch-only-140x10-v1/manifest.json"
    if R.digest(split)!=b.SPLIT_SHA:
        raise ValueError("official split manifest changed")
    groups={row["task"]:row["split"] for row in R.read(split)["tasks"]}
    prior=R.read(PRIOR/"final-verification.json")
    prior_lock=R.read(PRIOR/"cohort.lock.json")
    if (prior.get("complete") is not True or prior.get("completed_cases_verified")!=100
            or prior_lock["original_selection"]!=FREEZE or len(prior_lock["rows"])!=100):
        raise ValueError("second round requires the fully sealed original round")
    prior_rows={row["task"]:row for row in prior_lock["rows"]}
    rows=[]
    for item in locked:
        name=item["task"]
        if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)+",name):
            raise ValueError("invalid case ID")
        parent=R.ARCHIVE/"inputs"/name
        if R.digest(parent/"submission.json")!=item["submission"]:
            raise ValueError("frozen original version changed")
        rubric=R.BENCH/"tasks"/name/"tests/rubric.json"
        round_parent,retained=carried_parent(name,item["submission"],R.ARCHIVE)
        row=dict(task=name,original_submission_sha256=item["submission"],submission_sha256=retained,
                 parent_path=str(round_parent),previous_case_sha256=R.digest(PRIOR/"cases"/name/"result.json"),
                 traces=item["traces"],split=groups[name],
                 rubric_sha256=hashlib.sha256(rubric.read_bytes().replace(b"\r\n",b"\n")).hexdigest())
        original_row=prior_rows[name]
        if (original_row["submission_sha256"]!=item["submission"] or original_row["traces"]!=row["traces"]
                or original_row["rubric_sha256"]!=row["rubric_sha256"] or original_row["split"]!=row["split"]):
            raise ValueError(f"previous round task or rubric differs for {name}")
        R.trace_check(old,parent,row)
        R.trace_check(old,round_parent,row)
        rows.append(row)
    if any(row["split"] not in ("heldout","train") for row in rows):
        raise ValueError("invalid frozen split")
    prior_policy=PRIOR/"policy-before.json"
    if R.digest(prior_policy)!=prior_lock["policy_sha256"]:
        raise ValueError("prior frozen strategy changed")
    R.bind(ROOT/"policy-before.json",R.read(prior_policy))
    if R.digest(ROOT/"policy-before.json")!=prior_lock["policy_sha256"]:
        raise ValueError("second round did not load the recorded strategy")
    R.bind(ROOT/"cohort.lock.json",dict(run=BATCH,round=ROUND_NUMBER,rounds=1,slots=SLOTS,original_selection=FREEZE,rows=rows,
              previous_run=prior_lock["run"],previous_audit_sha256=R.digest(PRIOR/"final-verification.json"),
              policy_sha256=R.digest(ROOT/"policy-before.json"),registered_public_scopes=sorted(set(plans)&{x["task"] for x in rows})))
    key,_=old.resolve_key()
    if not key:
        raise RuntimeError("original model authorization unavailable")
    return cli,plans,rows,key


def score(row,build,recordings,place,old,cli,arm):
    if recordings is None:
        return None
    with judge:
        if stop.is_set(): raise RuntimeError("independent scorer paused at batch boundary")
        status(f"{arm}_independent_benchmark",row["task"])
        result=b.evaluate(row,build,recordings,place,old,cli)
    raw=R.read(place/"judge/result.json")
    if raw["submission_sha256"]!=R.digest(build/"submission.json") or raw["rubric_git_sha256"]!=row["rubric_sha256"]:
        raise ValueError("scored build or rubric identity changed")
    result["build"]=raw["submission_sha256"]
    return result


def case(row,ctx,cli,plans,guard,key):
    task=row["task"]
    place=ROOT/"cases"/task
    parent=Path(row["parent_path"])
    if (R.digest(parent/"submission.json")!=row["submission_sha256"]
            or R.digest(PRIOR/"cases"/task/"result.json")!=row["previous_case_sha256"]):
        raise ValueError("carried parent or preceding case receipt changed")
    policy=ROOT/"policy-before.json"
    done=place/"result.json"
    if done.is_file():
        value=R.read(done)
        if value["task"]!=task or value["parent"]!=row["submission_sha256"]:
            raise ValueError("sealed score table has the wrong parent")
        for arm,folder in (("baseline","base-score"),("candidate","child-score")):
            saved=value[arm]
            if saved and R.digest(place/folder/"judge/result.json")!=saved["score_sha256"]:
                raise ValueError("sealed scoring receipt changed")
        return value
    label=f"rsi100-r{ROUND_NUMBER}-{task}"
    baseline_replay,fault=b.healthy_replay(None,None,ctx[4],row,parent,place/"incoming",label+"-incoming")
    observed={}
    def draft(result,selected,replay,_fs,_transport,_row,_place,_label):
        observed.update(result=result,selected=selected,replay=replay)
        return result
    try:
        b.task_case(None,None,ctx,row,cli,plans,guard,key,parent,place,label,R.read(policy),R.digest(policy),draft=draft)
    except RuntimeError as exc:
        if str(exc)!="documented failure without a revision; inspect sealed Builder response":
            raise
        if not (place/"required-revision-missing.json").is_file():
            raise
        guard_pending()
        observed.update(result=dict(diagnostics=[dict(kind="settled_required_revision_missing")],training={}),
                        selected=parent,replay=baseline_replay)
    child_paths=[place/d/"candidate" for d in ("builder","post-interaction-builder","corrective-builder")]
    candidates=[x for x in child_paths if (x/"submission.json").is_file()]
    if len(candidates)>1:
        raise ValueError("multiple candidate builds for the same one-round case")
    candidate=candidates[0] if candidates else None
    child_replay=observed["replay"] if candidate is not None and observed["selected"]==candidate else None
    old=ctx[-1]
    baseline=score(row,parent,baseline_replay,place/"base-score",old,cli,"baseline")
    child=score(row,candidate,child_replay,place/"child-score",old,cli,"candidate") if candidate is not None else None
    retained=child if observed["selected"]!=parent else baseline
    if baseline and child:
        authority=("model","auth","benchmark","rubric_git_sha256","formula")
        raw=[R.read(place/d/"judge/result.json") for d in ("base-score","child-score")]
        if any(raw[0][k]!=raw[1][k] for k in authority):
            raise ValueError("baseline and candidate independent judges differ")
    value=dict(task=task,split=row["split"],parent=row["submission_sha256"],
               candidate_build=R.digest(candidate/"submission.json") if candidate else None,
               retained_build=R.digest(observed["selected"]/"submission.json"),baseline=baseline,candidate=child,retained=retained,
               outcome=("retained_verified_candidate" if child else "candidate_unscored" if candidate else "retained_original"),
               diagnostics=observed["result"]["diagnostics"],baseline_fault=fault)
    R.bind(done,value)
    status("sealed",task)
    return value


def report(rows):
    table=[]
    for row in rows:
        path=ROOT/"cases"/row["task"]/"result.json"
        result=R.read(path) if path.is_file() else {}
        record=dict(task=row["task"],split=row["split"],original_build=row["original_submission_sha256"],parent=row["submission_sha256"],
                    candidate_build=result.get("candidate_build"),retained_build=result.get("retained_build"),
                    outcome=result.get("outcome","pending"))
        for arm in ("baseline","candidate","retained"):
            for k in METRICS:
                item=result.get(arm)
                value=item["metrics"][k] if item else None
                record[f"{arm}_{k}"]=value
                if arm!="baseline":
                    before=record[f"baseline_{k}"]
                    record[f"{arm}_delta_{k}"]=value-before if value is not None and before is not None else None
        table.append(record)
    temp=ROOT/"results.tmp"
    with temp.open("w",encoding="utf-8-sig",newline="") as output:
        writer=csv.DictWriter(output,fieldnames=list(table[0]))
        writer.writeheader()
        writer.writerows(table)
    temp.replace(ROOT/"results.csv")


def main():
    ROOT.mkdir(exist_ok=True)
    if sys.argv[1:] == ["--report"]:
        report(R.read(ROOT/"cohort.lock.json")["rows"])
        return
    if sys.argv[1:] != ["--execute"]:
        raise ValueError("use --report to rebuild a saved table or --execute to start or resume live work")
    with short.old_coordinator_lock(), short.review_lock(ROOT/"coordinator.lock") as held:
        if not held: raise RuntimeError("another worker already owns this run")
        status("preflight")
        ctx=R.use_runtime()
        cli,plans,rows,key=preflight(ctx)
        guard_pending()
        adapter=deploy(HOME)
        R.bind(ROOT/"launch-binding.json",dict(run=BATCH,parallel_slots=SLOTS,adapter_sha256=adapter,
              cohort_sha256=R.digest(ROOT/"cohort.lock.json"),recorder="Infini isolated bwrap CPU / private Xvfb",
              selection_rule="retain original unless the candidate passes fixed replay; blind score is independent",
              rounds=1,round=ROUND_NUMBER))
        report(rows)
        old=ctx[-1]
        guard=old.C.BudgetGuard(short.NEW_LEDGER,project=old.B.PROJECT,uncapped=True,
                               authorization="User-approved second round of the frozen RSI4Game hundred-task batch")
        guard.preflight(required_cny=0.0)
        active_judge=ROUTE/"two_slot_judge.py"
        R.bind(ROOT/"judge-transport-cutover.json",dict(scope="new score jobs only",round=ROUND_NUMBER,
               baseline_and_candidate_scoring_logic_unchanged=True,transport_sha256=R.digest(active_judge)))
        b.JUDGE_ENTRY=active_judge
        install(ctx)
        def fixed(conn,fs,transport,row,parent,place,label):
            lane=thread_lanes[__import__("threading").get_ident()]
            status("recording_"+place.name,row["task"],recorder="Infini")
            return record(row,parent,place,label,lane,R,StartupParseError,parse_locations)
        R.fixed_replay=fixed
        status("running")
        reserved={lane:[] for lane in range(SLOTS)}
        fresh=[]
        for row in rows:
            folder=ROOT/"cases"/row["task"]
            if (folder/"result.json").is_file():
                case(row,ctx,cli,plans,guard,key)
                continue
            candidates=[folder/phase/"infini-claim.json" for phase in ("outgoing","incoming")]
            prior=next((R.read(path) for path in candidates if path.is_file()),None)
            if prior is None:
                fresh.append(row)
            else:
                reserved[prior["lane"]].append(row)
        thread_lanes={}
        def lane_job(lane,row):
            from threading import get_ident
            thread_lanes[get_ident()]=lane
            return case(row,ctx,cli,plans,guard,key)
        with ThreadPoolExecutor(max_workers=SLOTS) as pool:
            running={}
            def fill():
                used={lane for lane,_ in running.values()}
                for lane in sorted(set(range(SLOTS))-used):
                    source=reserved[lane] or fresh
                    if source:
                        row=source.pop(0)
                        running[pool.submit(lane_job,lane,row)]=(lane,row)
            fill()
            while running:
                finished,_=wait(running,return_when=FIRST_COMPLETED)
                for future in finished:
                    lane,row=running.pop(future)
                    error=future.exception()
                    if error is not None:
                        problem=dict(task=row["task"],error=f"{type(error).__name__}: {error}",
                                     traceback="".join(traceback.format_exception(error)))
                        R.write(ROOT/"cases"/row["task"]/"last-error.json",problem)
                        if not stop.is_set():
                            R.write(ROOT/"blocked.json",problem)
                            stop.set()
                    else:
                        report(rows)
                if not stop.is_set():
                    fill()
        report(rows)
        status("blocked" if stop.is_set() else "completed",ledger=short.ledger_status(short.NEW_LEDGER))


if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        status("failed",error=f"{type(exc).__name__}: {exc}")
        raise
