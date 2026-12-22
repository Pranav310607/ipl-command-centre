from flask import Blueprint, jsonify, request
from db import query, call_procedure, paginate, positive_int

players_bp = Blueprint("players", __name__)


# GET /api/players?role=Batsman&nationality=Indian&season=17&search=virat
@players_bp.route("/", methods=["GET"])
def get_players():
    role        = request.args.get("role")
    nationality = request.args.get("nationality")
    season      = request.args.get("season")
    search      = request.args.get("search")

    if season:
        # Filter by season via Contract join
        sql = """
            SELECT DISTINCT p.*
            FROM Player p
            JOIN Contract c ON c.player_id = p.player_id
            WHERE p.is_active = 1
              AND c.season_no = %s
        """
        params = [season]
        if role:
            sql += " AND p.role = %s"
            params.append(role)
        if nationality:
            sql += " AND p.nationality = %s"
            params.append(nationality)
        if search:
            sql += " AND p.name LIKE %s"
            params.append(f"%{search}%")
    else:
        sql = "SELECT * FROM Player WHERE is_active = 1"
        params = []
        if role:
            sql += " AND role = %s"
            params.append(role)
        if nationality:
            sql += " AND nationality = %s"
            params.append(nationality)
        if search:
            sql += " AND name LIKE %s"
            params.append(f"%{search}%")

    return jsonify(paginate(sql, params, " ORDER BY name, player_id"))


# GET /api/players/<id>
@players_bp.route("/<int:player_id>", methods=["GET"])
def get_player(player_id):
    row = query("SELECT * FROM Player WHERE player_id = %s", (player_id,), fetchone=True)
    if not row:
        return jsonify({"error": "Player not found"}), 404
    return jsonify(row)


# GET /api/players/<id>/batting
@players_bp.route("/<int:player_id>/batting", methods=["GET"])
def get_batting(player_id):
    row = query("""
        SELECT COUNT(*) AS innings, SUM(runs) AS total_runs, MAX(runs) AS highest_score,
               SUM(fours) AS fours, SUM(sixes) AS sixes,
               SUM(runs BETWEEN 50 AND 99) AS fifties, SUM(runs>=100) AS hundreds,
               calc_strike_rate(SUM(runs),SUM(balls)) AS strike_rate,
               ROUND(SUM(runs)/NULLIF(SUM(is_out),0),2) AS batting_avg
        FROM Batting_Score WHERE player_id=%s GROUP BY player_id
    """,(player_id,),True)
    return jsonify(row or {})


# GET /api/players/<id>/bowling
@players_bp.route("/<int:player_id>/bowling", methods=["GET"])
def get_bowling(player_id):
    row = query("""
        SELECT COUNT(*) AS innings, SUM(wickets) AS total_wickets,
               show_overs(SUM(balls_in(overs))) AS total_overs, SUM(maidens) AS maidens,
               ROUND(6.0*SUM(runs_conceded)/NULLIF(SUM(balls_in(overs)),0),2) AS economy,
               calc_bowling_avg(SUM(runs_conceded),SUM(wickets)) AS bowling_avg,
               SUM(wickets>=5) AS five_wicket_hauls,
               SUBSTRING_INDEX(GROUP_CONCAT(CONCAT(wickets,'/',runs_conceded)
                   ORDER BY wickets DESC,runs_conceded ASC),',',1) AS best_bowling
        FROM Bowling_Score WHERE player_id=%s GROUP BY player_id
    """,(player_id,),True)
    return jsonify(row or {})


# GET /api/players/<id>/career
@players_bp.route("/<int:player_id>/career", methods=["GET"])
def get_career(player_id):
    row = query("""
        SELECT cs.*, cs.matches_played AS matches,cs.runs AS total_runs,cs.wickets AS total_wickets,
               (SELECT COUNT(*) FROM Match_Summary WHERE player_of_match=cs.player_id) AS man_of_matches,
               p.name, p.role, p.nationality, p.batting_style, p.bowling_style
        FROM Career_Statistics cs
        JOIN Player p ON p.player_id = cs.player_id
        WHERE cs.player_id = %s
    """, (player_id,), fetchone=True)
    return jsonify(row or {})


# GET /api/players/<id>/matches
@players_bp.route("/<int:player_id>/matches", methods=["GET"])
def get_player_matches(player_id):
    limit = positive_int("per_page", 200) if "per_page" in request.args else 1000000
    rows = query("""
        SELECT m.*,m.team1_name AS first_team,m.team2_name AS second_team,
               m.venue_name AS venue,b.runs,b.balls,b.fours,b.sixes,b.is_out,
               w.wickets,w.runs_conceded,w.overs
        FROM v_match_schedule m
        LEFT JOIN (SELECT i.match_id,bs.* FROM Innings i JOIN Batting_Score bs USING(innings_id)
                   WHERE bs.player_id=%s) b USING(match_id)
        LEFT JOIN (SELECT i.match_id,bw.* FROM Innings i JOIN Bowling_Score bw USING(innings_id)
                   WHERE bw.player_id=%s) w USING(match_id)
        LEFT JOIN Match_Player mp ON mp.match_id=m.match_id AND mp.player_id=%s
        WHERE b.player_id IS NOT NULL OR w.player_id IS NOT NULL OR mp.player_id IS NOT NULL
        ORDER BY m.match_date DESC,m.match_id DESC LIMIT %s
    """, (player_id,player_id,player_id,limit))
    return jsonify(rows)


# GET /api/players/<id>/team?season=17  — which team a player is in
@players_bp.route("/<int:player_id>/team", methods=["GET"])
def get_player_team(player_id):
    season = request.args.get("season") or query("SELECT MAX(season_no) AS n FROM Contract WHERE player_id=%s",(player_id,),True)["n"]
    row = query("""
        SELECT t.team_id, t.name, t.short_name, t.logo_url, c.salary,
               CASE WHEN tc.player_id IS NOT NULL THEN 1 ELSE 0 END AS is_captain
        FROM Contract c
        JOIN Team t ON t.team_id = c.team_id
        LEFT JOIN Team_Captain tc ON tc.team_id   = c.team_id
                                  AND tc.player_id = c.player_id
                                  AND tc.season_no = c.season_no
        WHERE c.player_id = %s AND c.season_no = %s
        LIMIT 1
    """, (player_id, season), fetchone=True)
    return jsonify(row or {})


# POST /api/players/sync-stats/<id>  — recalculate career stats
@players_bp.route("/sync-stats/<int:player_id>", methods=["POST"])
def sync_stats(player_id):
    call_procedure("update_career_stats", (player_id,))
    return jsonify({"message": f"Career stats synced for player {player_id}"})
