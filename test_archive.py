"""Run with python -m unittest test_archive."""
import json
import unittest
from pathlib import Path

from build_archive import NOTICE, score_innings


def ball(bat=0, extras=None, dismissal=None, non_boundary=False):
    extras = extras or {}
    delivery = {"batter": "A", "non_striker": "B", "bowler": "C",
                "runs": {"batter": bat, "total": bat + sum(extras.values()),
                         "non_boundary": non_boundary}, "extras": extras}
    if dismissal:
        delivery["wickets"] = [{"kind": dismissal, "player_out": "A"}]
    return delivery


def innings(*balls):
    return score_innings({"team": "Mumbai Indians", "overs": [{"deliveries": balls}]},
                         {"A": "a", "B": "b", "C": "c"})


class Scoring(unittest.TestCase):
    def test_extra_deliveries(self):
        i = innings(ball(extras={"wides": 2}), ball(4, {"noballs": 1}), ball(extras={"legbyes": 2}))
        self.assertEqual((i["runs"], i["balls"]), (9, 1))
        self.assertEqual(i["bowl"][0], ["c", 1, 7, 0])
        self.assertEqual(i["bat"][0][1:5], [4, 2, 1, 0])

    def test_run_out(self):
        i = innings(ball(dismissal="run out"))
        self.assertEqual((i["wickets"], i["bowl"][0][3]), (1, 0))

    def test_retired_hurt(self):
        self.assertEqual(innings(ball(dismissal="retired hurt"))["wickets"], 0)

    def test_four_without_boundary(self):
        self.assertEqual(innings(ball(4, non_boundary=True))["bat"][0][3], 0)

    def test_bowler_credit(self):
        i = innings(ball(6), ball(dismissal="lbw"))
        self.assertEqual(i["ends"], [[6, 1]])
        self.assertEqual(i["bowl"][0], ["c", 2, 6, 1])


class Archive(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raw = Path(__file__).with_name("archive.js").read_text(encoding="utf-8")
        cls.data = json.loads(raw.removeprefix(NOTICE).strip().removesuffix(";"))
        cls.matches = cls.data["matches"]

    def test_identifiers_and_order(self):
        self.assertEqual(len(self.matches), len({m["id"] for m in self.matches}))
        dates = [m["date"] for m in self.matches]
        self.assertEqual(dates, sorted(dates, reverse=True))
        self.assertIn("2008", self.data["teams"])

    def test_scorecard_integrity(self):
        for m in self.matches:
            with self.subTest(match=m["id"]):
                codes = self.data["teams"][m["date"][:4]]
                self.assertTrue(set(m["teams"]) <= codes.keys())
                self.assertIn(m["winner"], [None, *m["teams"]])
                for i in m["innings"]:
                    self.assertIn(i["team"], m["teams"])
                    self.assertEqual(i["ends"][-1], [i["runs"], i["wickets"]])
                    for prev, curr in zip(i["ends"], i["ends"][1:]):
                        self.assertLessEqual(prev[0], curr[0])
                        self.assertLessEqual(prev[1], curr[1])
                    self.assertEqual(sum(b[1] for b in i["bowl"]), i["balls"])
                    self.assertLessEqual(sum(b[3] for b in i["bowl"]), i["wickets"])
                    self.assertLessEqual(sum(b[1] for b in i["bat"]), i["runs"])
                    for row in i["bat"] + i["bowl"]:
                        self.assertIn(row[0], self.data["names"])

    def test_no_result_and_double_super_over(self):
        self.assertTrue(any(len(m["innings"]) == 1 and not m["winner"] for m in self.matches))
        self.assertTrue(any(len(m["innings"]) == 6 and m["winner"] for m in self.matches))

    def test_2026_final(self):
        m = next(m for m in self.matches if m["id"] == "1535465")
        self.assertEqual(m["winner"], "RCB")
        self.assertEqual([(i["runs"], i["wickets"], i["balls"]) for i in m["innings"]],
                         [(155, 8, 120), (161, 5, 108)])


if __name__ == "__main__":
    unittest.main()
