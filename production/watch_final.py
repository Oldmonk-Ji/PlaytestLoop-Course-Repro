"""Produce the final verified report once the existing coordinator reaches a terminal state."""
from pathlib import Path
import csv
import json
import time

from audit_scores import audit
from summarize import ROOT


def main():
    state_file=ROOT/"state.json"
    while True:
        try:
            state=json.loads(state_file.read_bytes())
        except (OSError, ValueError):
            time.sleep(5)
            continue
        if state["state"] in ("completed","blocked","failed"):
            break
        time.sleep(25)
    receipt=audit()
    if not receipt["complete"]:
        print(f"Stopped with {receipt['completed_cases_verified']}/100 verified case results.")
        return
    d=receipt["summary"]
    lines=[
        "# RSI4Game 原始 100 题 · 第二轮优化",
        "",
        f"跑次 **{d['run']}**。固定分母 **100**，已逐题核验 **{d['completed']}/100**。",
        "原版与候选为本批新录制和独立评分。最终保留版引用其对应构建的评分。",
        "",
        "| 口径 | 有效配对 / 100 | 原版均分 | 优化后均分 | 平均分差 | 胜 / 平 / 负 |",
        "|---|---:|---:|---:|---:|---:|",
    ]
    def fmt(value):
        return f"{value:.4f}" if value is not None else "—"
    for label, name in (("候选", "candidate"),("最终保留", "retained")):
        group=d[name]
        m=group["metrics"]["Overall"]
        lines.append(
            f"| {label} | {group['n']}/100 | {fmt(m['baseline'])} | {fmt(m['arm'])} | {fmt(m['delta'])} | "
            f"{m['wins']} / {m['ties']} / {m['losses']} |"
        )
    lines.extend(["",f"已核验独立评分 **{receipt['scores_verified']}** 份。"
                  f"其中原版 **{d['aligned_baselines']}** 份，候选 **{d['measured_candidates']}** 份；"
                  f"最终保留版可报分 **{d['measured_retained']}** 题。",
                  "",
                  "[100 题逐题 CSV](results.csv) · [校验回执](final-verification.json)"])
    tmp=ROOT/"REPORT.tmp"
    tmp.write_text("\n".join(lines)+"\n",encoding="utf8")
    tmp.replace(ROOT/"REPORT.md")
    print("Final round audit and report written.")


if __name__=="__main__":
    main()
