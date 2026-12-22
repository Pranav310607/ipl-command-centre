"""Recreate the MySQL records from the same Cricsheet ZIP as archive.js."""
import argparse
import json
from collections import Counter, defaultdict
from pathlib import Path
from zipfile import ZipFile

from build_archive import TEAMS, score_innings

CODES = "CSK MI RCB KKR DC PBKS RR SRH LSG GT DEC KTK PWI RPS GL".split()
TEAM_ID = {code: i for i, code in enumerate(CODES, 1)}
TEAM_ID.update(DD=5, KXIP=6)
TEAM_NAMES = {code: name for name, code in TEAMS.items()}
TEAM_NAMES["RPS"] = "Rising Pune Supergiant"


def club(name):
    return TEAM_ID[TEAMS[name]]


def display(balls):
    return f"{balls // 6}.{balls % 6}"


def literal(value):
    if value is None:
        return "NULL"
    if isinstance(value, str):
        return "'" + value.replace("\\", "\\\\").replace("'", "''") + "'"
    return str(int(value))


def block(out, table, columns, rows):
    for offset in range(0, len(rows), 350):
        values = ["(" + ",".join(map(literal, row)) + ")" for row in rows[offset:offset+350]]
        out.write(f"INSERT INTO {table} ({columns}) VALUES\n" + ",\n".join(values) + ";\n\n")


def breakdown(innings):
    """Charge only bat runs, wides and no-balls to bowlers."""
    totals = defaultdict(Counter)
    for over in innings["overs"]:
        conceded = legal = 0
        bowlers = set()
        for ball in over["deliveries"]:
            who = ball["bowler"]
            bowlers.add(who)
            extra = ball.get("extras", {})
            totals[who].update(extra)
            legal += not ("wides" in extra or "noballs" in extra)
            conceded += ball["runs"]["batter"] + extra.get("wides", 0) + extra.get("noballs", 0)
        if len(bowlers) == 1 and legal >= 6 and not conceded:
            totals[who]["maidens"] += 1
    return totals


def generate(source, output):
    seasons, venues, players, squads, appearances = Counter(), {}, {}, set(), set()
    matches, summaries, innings, batting, bowling, tie_breaks = [], [], [], [], [], []
    awards = defaultdict(Counter)
    with ZipFile(source) as z:
        files = sorted((p for p in z.namelist() if p.endswith(".json")), key=lambda p: int(Path(p).stem))
        for file in files:
            game = json.loads(z.read(file))
            info = game["info"]
            key = int(Path(file).stem)
            season = int(info["dates"][0][:4]) - 2007
            seasons[season] += 1
            venue = venues.setdefault((info["venue"], info.get("city")), len(venues)+1)
            event, result, toss = info["event"], info["outcome"], info["toss"]
            t1, t2 = map(club, info["teams"])
            winner = result.get("winner") or result.get("eliminator")
            method = "Super Over" if result.get("eliminator") else result.get("method")
            target = next((i["target"] for i in game["innings"] if "target" in i), {})
            matches.append((key, season, event.get("match_number"), event.get("stage","League"),
                            info["dates"][0], t1, t2, club(winner) if winner else None, venue,
                            "Completed" if winner else "No result", method, target.get("runs"),
                            str(target["overs"]) if "overs" in target else None))
            ids = info["registry"]["people"]
            by_uid = {uid: name for name, uid in ids.items()}

            def register(uid, team):
                pid = players.setdefault(uid, (len(players)+1, by_uid[uid]))[0]
                appearances.add((key, team, pid))
                squads.add((team, pid, season))
                return pid

            for team, names in info["players"].items():
                for name in names:
                    register(ids[name], club(team))
            potm = info.get("player_of_match", [])
            by = result.get("by", {})
            summaries.append((key, season, club(toss["winner"]), toss["decision"].title(),
                              by.get("runs"), by.get("wickets"), players[ids[potm[0]]][0] if potm else None))
            for no, raw in enumerate(game["innings"], 1):
                team = club(raw["team"])
                i = score_innings(raw, ids)
                if raw.get("super_over"):
                    tie_breaks.append((key, no-2, team, i["runs"], i["wickets"], i["balls"]))
                    continue
                iid = len(innings)+1
                extra = i["runs"] - sum(row[1] for row in i["bat"])
                innings.append((iid, key, season, no, team, i["runs"], i["wickets"], display(i["balls"]),
                                extra, "miscounted_overs" in raw))
                for uid, runs, balls, fours, sixes, out in i["bat"]:
                    pid = register(uid, team)
                    batting.append((iid, pid, runs, balls, fours, sixes,
                                    out not in ("", "retired hurt"), out or None))
                    awards[(season,"Most runs")][pid] += runs
                extra_by_bowler = breakdown(raw)
                for uid, balls, runs, wickets in i["bowl"]:
                    pid = register(uid, t2 if team == t1 else t1)
                    extras = extra_by_bowler[by_uid[uid]]
                    bowling.append((iid, pid, display(balls), extras["maidens"], wickets,
                                    runs, extras["wides"], extras["noballs"]))
                    awards[(season,"Most wickets")][pid] += wickets

    with output.open("w", encoding="utf8", newline="\n") as out:
        out.write("-- Generated with build_records.py from Cricsheet IPL JSON.\n"
                  "-- https://cricsheet.org/ | ODC-By 1.0 | See DATA-LICENSE.txt\n"
                  "USE IPL_DB;\nSET NAMES utf8mb4;\nSTART TRANSACTION;\n")
        block(out, "Team", "team_id,name,short_name",
              [(TEAM_ID[c], TEAM_NAMES[c], c) for c in CODES])
        block(out, "Season", "season_no,year,total_matches,host_country",
              [(s, s+2007, n, None) for s,n in sorted(seasons.items())])
        block(out, "Stadium", "stadium_id,name,city", [(v,*k) for k,v in venues.items()])
        block(out, "Player", "player_id,name,registry_id", [(pid,n,u) for u,(pid,n) in players.items()])
        block(out, "Contract", "team_id,player_id,season_no", sorted(squads))
        block(out, "Matches", "match_id,season_no,match_no,match_type,match_date,team1,team2,winner,venue,status,method,target_runs,target_overs", matches)
        block(out, "Match_Player", "match_id,team_id,player_id", sorted(appearances))
        block(out, "Match_Summary", "match_id,season_no,toss_winner,decision,win_by_runs,win_by_wickets,player_of_match", summaries)
        block(out, "Innings", "innings_id,match_id,season_no,innings_no,batting_team,runs,wickets,overs,extras,miscounted", innings)
        block(out, "Batting_Score", "innings_id,player_id,runs,balls,fours,sixes,is_out,dismissal", batting)
        block(out, "Bowling_Score", "innings_id,player_id,overs,maidens,wickets,runs_conceded,wides,no_balls", bowling)
        block(out, "Super_Over", "match_id,sequence_no,batting_team,runs,wickets,legal_balls", tie_breaks)
        leaders = [(label, totals.most_common(1)[0][0], s) for (s,label),totals in sorted(awards.items())
                   if list(totals.values()).count(max(totals.values())) == 1]
        block(out, "Awards", "award_name,player_id,season_no", leaders)
        out.write("COMMIT;\n")
    print(len(matches), "matches,",len(players),"players,",len(batting),"batting and",len(bowling),"bowling rows")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    generate(parser.parse_args().source, Path(__file__).with_name("records.sql"))
