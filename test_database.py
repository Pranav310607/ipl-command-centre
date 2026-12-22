"""Read-only checks for a fresh import. Run with python -m unittest test_database."""
import json
from pathlib import Path
import unittest

from db import query
from build_archive import NOTICE


class ImportedScorebook(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        script = Path(__file__).with_name("archive.js").read_text(encoding="utf-8")
        cls.matches = json.loads(script.removeprefix(NOTICE).strip()[:-1])["matches"]

    def test_all_innings(self):
        expected = {(int(m["id"]), no): (i["runs"], i["wickets"], i["balls"])
                    for m in self.matches for no, i in enumerate(m["innings"][:2], 1)}
        rows = query("SELECT match_id,innings_no,runs,wickets,balls_in(overs) AS balls FROM Innings")
        actual = {(r["match_id"],r["innings_no"]): (r["runs"],r["wickets"],r["balls"]) for r in rows}
        self.assertEqual(expected,actual)

    def test_legals_and_extras(self):
        self.assertEqual(query("""
            SELECT i.innings_id FROM Innings i
            LEFT JOIN (SELECT innings_id,SUM(runs) AS runs,SUM(is_out) AS outs
                       FROM Batting_Score GROUP BY innings_id) b USING(innings_id)
            LEFT JOIN (SELECT innings_id,SUM(balls_in(overs)) AS balls,SUM(wickets) AS wickets
                       FROM Bowling_Score GROUP BY innings_id) w USING(innings_id)
            WHERE b.runs IS NULL OR w.balls IS NULL OR b.runs+i.extras<>i.runs
               OR w.balls<>balls_in(i.overs) OR b.outs<>i.wickets OR w.wickets>i.wickets
        """), [])

    def test_margin_for_unadjusted_results(self):
        rows = query("""
            SELECT m.match_id FROM Matches m JOIN Match_Summary s USING(match_id)
            JOIN Innings a ON a.match_id=m.match_id AND a.innings_no=1
            JOIN Innings b ON b.match_id=m.match_id AND b.innings_no=2
            WHERE m.status='Completed' AND m.method IS NULL AND NOT (
              (m.winner=a.batting_team AND a.runs>b.runs AND COALESCE(s.win_by_runs,0)=a.runs-b.runs)
              OR (m.winner=b.batting_team AND b.runs>a.runs AND COALESCE(s.win_by_wickets,0)=10-b.wickets))
        """)
        self.assertEqual(rows,[])

    def test_aggregate_scores(self):
        totals = query("SELECT SUM(runs) AS runs,SUM(wickets) AS wickets FROM Career_Statistics",fetchone=True)
        self.assertEqual(totals["runs"],sum(b[1] for m in self.matches for i in m["innings"][:2] for b in i["bat"]))
        self.assertEqual(totals["wickets"],sum(b[3] for m in self.matches for i in m["innings"][:2] for b in i["bowl"]))

    def test_overs(self):
        row=query("SELECT calc_economy(22,3.4) AS economy,balls_in(3.6) AS invalid,"
                  "show_overs(balls_in(3.4)+balls_in(2.5)) AS combined",fetchone=True)
        self.assertEqual(row["economy"],6)
        self.assertIsNone(row["invalid"])
        self.assertEqual(str(row["combined"]),"6.3")

    def test_standings(self):
        by_season = query("""
            SELECT season_no,SUM(matches_played) AS played,SUM(points) AS points,
                   SUM(wins) AS wins,SUM(losses) AS losses FROM Points_Table GROUP BY season_no
        """)
        for row in by_season:
            season = str(row["season_no"]+2007)
            games = [m for m in self.matches if m["date"].startswith(season) and not m["stage"]]
            self.assertEqual(row["played"],2*len(games))
            self.assertEqual(row["points"],2*len(games))
            self.assertEqual(row["wins"],row["losses"])

    def test_champions(self):
        self.assertEqual(query("""
            SELECT s.season_no FROM Season s LEFT JOIN Matches m ON m.final_season=s.season_no
            WHERE m.winner IS NULL OR NOT (m.winner <=> s.winner_team_id)
               OR NOT (s.runner_up_id <=> IF(m.winner=m.team1,m.team2,m.team1))
        """),[])
        self.assertEqual(query("SELECT SUM(trophies) AS n FROM Team",fetchone=True)["n"],
                         sum(m["stage"]=="Final" for m in self.matches))


if __name__ == "__main__":
    unittest.main()
