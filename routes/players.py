from flask import Blueprint, jsonify, request
from db import query, call_procedure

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

    sql += " ORDER BY name"
    rows = query(sql, params)
    return jsonify(rows)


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
    row = query("SELECT * FROM v_batting_stats WHERE player_id = %s", (player_id,), fetchone=True)
    return jsonify(row or {})


# GET /api/players/<id>/bowling
@players_bp.route("/<int:player_id>/bowling", methods=["GET"])
def get_bowling(player_id):
    row = query("SELECT * FROM v_bowling_stats WHERE player_id = %s", (player_id,), fetchone=True)
    return jsonify(row or {})


# GET /api/players/<id>/career
@players_bp.route("/<int:player_id>/career", methods=["GET"])
def get_career(player_id):
    row = query("""
        SELECT cs.*, p.name, p.role, p.nationality, p.batting_style, p.bowling_style
        FROM Career_Statistics cs
        JOIN Player p ON p.player_id = cs.player_id
        WHERE cs.player_id = %s
    """, (player_id,), fetchone=True)
    return jsonify(row or {})


# GET /api/players/<id>/matches
@players_bp.route("/<int:player_id>/matches", methods=["GET"])
def get_player_matches(player_id):
    rows = query("""
        SELECT
            m.match_id,
            m.match_date,
            m.match_type,
            m.season_no,
            t1.name  AS team1,
            t2.name  AS team2,
            tw.name  AS winner,
            st.name  AS venue,
            bs.runs,
            bs.balls,
            bs.fours,
            bs.sixes,
            bs.is_out,
            bw.wickets,
            bw.runs_conceded,
            bw.overs
        FROM Matches m
        JOIN Team    t1 ON t1.team_id  = m.team1
        JOIN Team    t2 ON t2.team_id  = m.team2
        LEFT JOIN Team   tw ON tw.team_id  = m.winner
        LEFT JOIN Stadium st ON st.stadium_id = m.venue
        JOIN Innings i   ON i.match_id   = m.match_id
        LEFT JOIN Batting_Score bs ON bs.innings_id = i.innings_id
                                   AND bs.player_id  = %s
        LEFT JOIN Bowling_Score bw ON bw.innings_id = i.innings_id
                                   AND bw.player_id  = %s
        WHERE bs.player_id = %s OR bw.player_id = %s
        ORDER BY m.match_date DESC
    """, (player_id, player_id, player_id, player_id))
    return jsonify(rows)


# GET /api/players/<id>/team?season=17  — which team a player is in
@players_bp.route("/<int:player_id>/team", methods=["GET"])
def get_player_team(player_id):
    season = request.args.get("season", "17")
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
