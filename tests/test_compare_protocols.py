from copy import deepcopy
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from verify import load
from compare_protocols import both, compare, coupled_scores, deltas, read_formal


class ComparisonTests(unittest.TestCase):
    def test_formal_rounds_reconcile(self):
        records = read_formal(ROOT / "evidence/formal25-rounds-01-02.json")
        paired = [coupled_scores(row) for row in records.values() if both(coupled_scores(row))]
        result = deltas(paired)
        self.assertEqual(result["pairs"], 23)
        self.assertAlmostEqual(result["before"], 22.31697, places=5)
        self.assertAlmostEqual(result["after"], 22.01685, places=5)

    def test_common_case_comparison_does_not_fill_missing(self):
        first = load(ROOT / "evidence/round-01.json")[:2]
        later = deepcopy(first)
        for row in later[0]["tasks"]:
            row["baseline"] = row["retained_score"]
        formal = read_formal(ROOT / "evidence/formal25-rounds-01-02.json")
        result = compare(formal, first, later)
        self.assertEqual(result["different_formal_first_parent"], 4)
        self.assertEqual(result["formal_25_on_common"]["pairs"], 23)
        self.assertEqual(result["frozen_100_on_common"]["delta"], 0.0)
