from flask import Blueprint, jsonify, request
from db import query, call_procedure, paginate

matches_bp = Blueprint("matches", __name__)


# GET /api/matches?season=17&team=2&type=Final
@matches_bp.route("/", methods=["GET"])
def get_matches():
    season     = request.args.get("season")
    team       = request.args.get("team")
    match_type = request.args.get("type")

    sql    = "SELECT * FROM v_match_schedule WHERE 1=1"
    params = []

    if season:
        sql += " AND season_no = %s"
        params.append(season)
    if team:
        if team.isdecimal():
            sql += " AND (team1 = %s OR team2 = %s)"
            params.extend([team, team])
        else:
            sql += " AND (team1_name LIKE %s OR team2_name LIKE %s OR team1_short=%s OR team2_short=%s)"
            params.extend([f"%{team}%", f"%{team}%", team, team])

    if match_type:
        sql += " AND match_type = %s"
        params.append(match_type)

    return jsonify(paginate(sql, params, " ORDER BY match_date DESC,match_id DESC"))


# GET /api/matches/<id>
@matches_bp.route("/<int:match_id>", methods=["GET"])
def get_match(match_id):
    row = query("""
        SELECT * FROM v_match_schedule WHERE match_id = %s
    """, (match_id,), fetchone=True)
    if not row:
        return jsonify({"error": "Match not found"}), 404
    return jsonify(row)


# GET /api/matches/<id>/summary
@matches_bp.route("/<int:match_id>/summary", methods=["GET"])
def get_match_summary(match_id):
    row = query("""
        SELECT
            ms.*,
            tw.name  AS toss_winner_name,
            p.name   AS player_of_match_name,
            p.role   AS player_of_match_role
        FROM Match_Summary ms
        LEFT JOIN Team   tw ON tw.team_id   = ms.toss_winner
        LEFT JOIN Player p  ON p.player_id  = ms.player_of_match
        WHERE ms.match_id = %s
    """, (match_id,), fetchone=True)
    return jsonify(row or {})


# GET /api/matches/<id>/scorecard  — full scorecard via stored procedure
@matches_bp.route("/<int:match_id>/scorecard", methods=["GET"])
def get_scorecard(match_id):
    results = call_procedure("get_match_scorecard", (match_id,))
    return jsonify({
        "super_overs": query("SELECT * FROM Super_Over WHERE match_id=%s ORDER BY sequence_no",(match_id,)),
        "match_info": results[0][0] if results and results[0] else {},
        "batting":    results[1]    if len(results) > 1 else [],
        "bowling":    results[2]    if len(results) > 2 else []
    })


# GET /api/matches/<id>/innings
@matches_bp.route("/<int:match_id>/innings", methods=["GET"])
def get_innings(match_id):
    rows = query("""
        SELECT
            i.innings_id,
            i.innings_no,
            t.name       AS batting_team,
            t.short_name AS batting_team_short,
            i.runs,
            i.wickets,
            i.overs,
            i.extras
        FROM Innings i
        JOIN Team t ON t.team_id = i.batting_team
        WHERE i.match_id = %s
        ORDER BY i.innings_no
    """, (match_id,))
    return jsonify(rows)


# GET /api/matches/<id>/innings/<no>/batting
@matches_bp.route("/<int:match_id>/innings/<int:innings_no>/batting", methods=["GET"])
def get_batting_scorecard(match_id, innings_no):
    rows = query("""
        SELECT
            p.player_id,
            p.name          AS batsman,
            p.profile_image,
            bs.runs,
            bs.balls,
            bs.fours,
            bs.sixes,
            bs.is_out,
            bs.dismissal,
            ROUND((bs.runs * 100.0) / NULLIF(bs.balls, 0), 2) AS strike_rate
        FROM Batting_Score bs
        JOIN Innings i ON i.innings_id = bs.innings_id
        JOIN Player  p ON p.player_id  = bs.player_id
        WHERE i.match_id   = %s
          AND i.innings_no = %s
        ORDER BY bs.runs DESC
    """, (match_id, innings_no))
    return jsonify(rows)


# GET /api/matches/<id>/innings/<no>/bowling
@matches_bp.route("/<int:match_id>/innings/<int:innings_no>/bowling", methods=["GET"])
def get_bowling_scorecard(match_id, innings_no):
    rows = query("""
        SELECT
            p.player_id,
            p.name          AS bowler,
            p.profile_image,
            bw.overs,
            bw.maidens,
            bw.wickets,
            bw.runs_conceded,
            bw.wides,
            bw.no_balls,
            calc_economy(bw.runs_conceded,bw.overs) AS economy
        FROM Bowling_Score bw
        JOIN Innings i ON i.innings_id = bw.innings_id
        JOIN Player  p ON p.player_id  = bw.player_id
        WHERE i.match_id   = %s
          AND i.innings_no = %s
        ORDER BY bw.wickets DESC, bw.runs_conceded ASC
    """, (match_id, innings_no))
    return jsonify(rows)
