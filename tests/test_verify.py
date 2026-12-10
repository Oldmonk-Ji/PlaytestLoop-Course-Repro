from copy import deepcopy
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))
from verify import load, matched_replay_control, report, score_valid


class EvidenceTests(unittest.TestCase):
    def setUp(self):
        self.evidence = PROJECT / "evidence" / "round-01.json"

    def test_sealed_results_recompute(self):
        ledger, _, digest = load(self.evidence)
        result = report(ledger, digest)
        self.assertEqual(result["coverage"], {"baseline": 96, "candidate_score": 75, "retained_score": 97})
        self.assertEqual(result["candidate"]["pairs"], 74)
        self.assertEqual(result["retained"]["pairs"], 96)
        self.assertAlmostEqual(result["retained"]["metrics"]["Overall"]["delta"], 0.20033068783)
        self.assertEqual(result["diagnostic_requested"], 0)

    def check_modified(self, change, error, previous=None):
        ledger = json.loads(self.evidence.read_bytes())
        change(ledger)
        with TemporaryDirectory() as directory:
            path = Path(directory) / "mutated.json"
            path.write_text(json.dumps(ledger), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, error):
                load(path, previous)

    def test_duplicate_task_cannot_mask_missing_case(self):
        self.check_modified(lambda data: data["tasks"].__setitem__(1, deepcopy(data["tasks"][0])), "100 distinct")

    def test_retained_result_must_match_selected_arm(self):
        self.check_modified(lambda data: data["tasks"][0].update(retained_score=None),
                            "retained score must reference its arm")

    def test_previous_result_defines_next_parent(self):
        ledger, index, _ = load(self.evidence)
        self.check_modified(lambda data: data.update(round=2), "parent, input, or rubric changed", (ledger, index))

    def test_zero_is_valid_and_bools_are_rejected(self):
        build = "a" * 64
        score = dict(build=build, receipt_sha256="b" * 64, metrics=dict(M=0, D=0, V=0, A=0, Overall=0))
        score_valid(score, build, "zero-score")
        score["metrics"]["M"] = False
        with self.assertRaisesRegex(ValueError, "invalid score value"):
            score_valid(score, build, "wrong-type")


    def test_next_round_can_carry_all_preceding_retained_builds(self):
        ledger, index, _ = load(self.evidence)
        continued = deepcopy(ledger)
        continued["round"] = 2
        for row in continued["tasks"]:
            row["parent"] = row["retained"]
            row["baseline"] = row["retained_score"]
            row["candidate"] = None
            row["candidate_score"] = None
        with TemporaryDirectory() as directory:
            path = Path(directory) / "lineage-fixture.json"
            path.write_text(json.dumps(continued), encoding="utf-8")
            _, checked, _ = load(path, (ledger, index))
        self.assertEqual(len(checked), 100)
        control = matched_replay_control(continued, index)
        self.assertEqual(control, dict(pairs=97, mean_signed_delta=0.0, median_absolute_delta=0.0, changed=0))
