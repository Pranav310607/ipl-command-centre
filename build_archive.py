"""Build the file:// compatible scorebook from Cricsheet's IPL JSON zip."""
import argparse
import json
from pathlib import Path
from zipfile import ZipFile

TEAMS = {
    "Chennai Super Kings": "CSK", "Delhi Capitals": "DC",
    "Delhi Daredevils": "DD", "Deccan Chargers": "DEC",
    "Gujarat Lions": "GL", "Gujarat Titans": "GT",
    "Kings XI Punjab": "KXIP", "Kochi Tuskers Kerala": "KTK",
    "Kolkata Knight Riders": "KKR", "Lucknow Super Giants": "LSG",
    "Mumbai Indians": "MI", "Punjab Kings": "PBKS",
    "Pune Warriors": "PWI", "Rajasthan Royals": "RR",
    "Rising Pune Supergiant": "RPS", "Rising Pune Supergiants": "RPS",
    "Royal Challengers Bangalore": "RCB", "Royal Challengers Bengaluru": "RCB",
    "Sunrisers Hyderabad": "SRH",
}
BOWLER_WICKETS = {"bowled", "lbw", "caught", "caught and bowled", "stumped", "hit wicket"}
NOTICE = ("// Derived from Cricsheet IPL JSON (https://cricsheet.org), ODC-By 1.0. "
          "See DATA-LICENSE.txt.\nwindow.IPL = ")


def score_innings(innings, ids):
    """Keep legal balls as integers. Compute the graph and both tables in one pass."""
    batting, bowling, ends = {}, {}, []
    penalty = innings.get("penalty_runs", {})
    runs = penalty.get("pre", 0)
    wickets = balls = 0

    def batter(name):
        # id, runs, balls faced, fours, sixes, dismissal
        return batting.setdefault(name, [ids[name], 0, 0, 0, 0, ""])

    for over in innings["overs"]:
        for delivery in over["deliveries"]:
            score = delivery["runs"]
            extras = delivery.get("extras", {})
            bat = batter(delivery["batter"])
            batter(delivery["non_striker"])
            name = delivery["bowler"]
            # id, legal balls, runs conceded, wickets
            bowl = bowling.setdefault(name, [ids[name], 0, 0, 0])
            legal = not ("wides" in extras or "noballs" in extras)
            balls += legal
            runs += score["total"]
            bat[1] += score["batter"]
            bat[2] += int("wides" not in extras)
            if not score.get("non_boundary"):
                bat[3] += int(score["batter"] == 4)
                bat[4] += int(score["batter"] == 6)
            bowl[1] += legal
            bowl[2] += score["batter"] + extras.get("wides", 0) + extras.get("noballs", 0)
            for w in delivery.get("wickets", []):
                kind = w["kind"]
                wickets += int(kind != "retired hurt")
                credited = kind in BOWLER_WICKETS
                bowl[3] += int(credited)
                batter(w["player_out"])[5] = kind + (" · " + name if credited else "")
        ends.append([runs, wickets])
    runs += penalty.get("post", 0)
    if ends:
        ends[-1][0] = runs
    return dict(team=TEAMS[innings["team"]], runs=runs, wickets=wickets, balls=balls,
                ends=ends, bat=list(batting.values()), bowl=list(bowling.values()))


def match(key, game, players, teams):
    info = game["info"]
    date = info["dates"][0]
    names = info["teams"]
    teams.setdefault(date[:4], {}).update({TEAMS[t]: t for t in names})
    ids = {}
    for name, uid in info["registry"]["people"].items():
        ids[name] = uid
    innings = [score_innings(i, ids) for i in game["innings"]]
    for i in innings:
        for line in i["bat"] + i["bowl"]:
            players.add(line[0])
    event, outcome = info["event"], info["outcome"]
    winner = TEAMS.get(outcome.get("winner") or outcome.get("eliminator"))
    result = "No result"
    if outcome.get("eliminator"):
        result = f"{winner} won in a Super Over"
    elif winner:
        unit, margin = next(iter(outcome["by"].items()))
        result = f"{winner} won by {margin} {unit.rstrip('s') if margin == 1 else unit}"
        if "method" in outcome:
            result += " (" + outcome["method"] + ")"
    toss = info["toss"]
    return dict(id=key, date=date, teams=[TEAMS[t] for t in names],
                stage=event.get("stage", ""), number=event.get("match_number"),
                venue=info["venue"], city=info.get("city", ""), result=result, winner=winner,
                toss=[TEAMS[toss["winner"]], toss["decision"]],
                award=", ".join(info.get("player_of_match", [])),
                target=next((i.get("target") for i in game["innings"] if i.get("target")), None),
                innings=innings)


def build(source, folder):
    used, names, teams, matches = set(), {}, {}, []
    with ZipFile(source) as z:
        for member in sorted(z.namelist()):
            if not member.endswith(".json"):
                continue
            game = json.loads(z.read(member))
            names.update({uid: name for name, uid in game["info"]["registry"]["people"].items()})
            matches.append(match(Path(member).stem, game, used, teams))
        license_text = z.read("LICENSE.txt")
    if not matches:
        raise ValueError("No match files found")
    matches.sort(key=lambda m: (m["date"], m["number"] or 0, m["id"]), reverse=True)
    data = dict(teams=teams, names={uid: names[uid] for uid in sorted(used)}, matches=matches)
    text = json.dumps(data, ensure_ascii=True, separators=(",", ":"))
    folder.joinpath("archive.js").write_bytes((NOTICE + text + ";\n").encode())
    folder.joinpath("DATA-LICENSE.txt").write_bytes(license_text)
    print(f"{len(matches)} matches, {len(teams)} seasons, {len(used)} players")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip_path", type=Path)
    args = parser.parse_args()
    build(args.zip_path, Path(__file__).resolve().parent)
