from flask import Blueprint, jsonify, request
from db import query, call_procedure

seasons_bp = Blueprint("seasons", __name__)


# GET /api/seasons
@seasons_bp.route("/", methods=["GET"])
def get_seasons():
    rows = query("""
        SELECT
            s.*,
            tw.name       AS winner_name,
            tw.short_name AS winner_short,
            tw.logo_url   AS winner_logo,
            ru.name       AS runner_up_name,
            ru.short_name AS runner_up_short
        FROM Season s
        LEFT JOIN Team tw ON tw.team_id = s.winner_team_id
        LEFT JOIN Team ru ON ru.team_id = s.runner_up_id
        ORDER BY s.season_no DESC
    """)
    return jsonify(rows)


# GET /api/seasons/<no>
@seasons_bp.route("/<int:season_no>", methods=["GET"])
def get_season(season_no):
    row = query("""
        SELECT
            s.*,
            tw.name       AS winner_name,
            tw.short_name AS winner_short,
            tw.logo_url   AS winner_logo,
            ru.name       AS runner_up_name,
            ru.short_name AS runner_up_short
        FROM Season s
        LEFT JOIN Team tw ON tw.team_id = s.winner_team_id
        LEFT JOIN Team ru ON ru.team_id = s.runner_up_id
        WHERE s.season_no = %s
    """, (season_no,), fetchone=True)
    if not row:
        return jsonify({"error": "Season not found"}), 404
    return jsonify(row)


# GET /api/seasons/<no>/standings
@seasons_bp.route("/<int:season_no>/standings", methods=["GET"])
def get_standings(season_no):
    rows = query("""
        SELECT * FROM v_points_table
        WHERE season_no = %s
        ORDER BY points DESC, nrr DESC
    """, (season_no,))
    return jsonify(rows)


# GET /api/seasons/<no>/matches
@seasons_bp.route("/<int:season_no>/matches", methods=["GET"])
def get_season_matches(season_no):
    rows = query("""
        SELECT * FROM v_match_schedule
        WHERE season_no = %s
        ORDER BY match_date
    """, (season_no,))
    return jsonify(rows)


# GET /api/seasons/<no>/awards
@seasons_bp.route("/<int:season_no>/awards", methods=["GET"])
def get_season_awards(season_no):
    rows = query("""
        SELECT * FROM v_season_awards
        WHERE season_no = %s
        ORDER BY award_name
    """, (season_no,))
    return jsonify(rows)


# GET /api/seasons/<no>/top-batsmen?limit=10
@seasons_bp.route("/<int:season_no>/top-batsmen", methods=["GET"])
def top_batsmen(season_no):
    limit = int(request.args.get("limit", 10))
    rows = query("""
        SELECT
            p.player_id,
            p.name,
            p.nationality,
            p.profile_image,
            t.name       AS team_name,
            t.short_name,
            SUM(bs.runs)                                                          AS total_runs,
            MAX(bs.runs)                                                          AS highest_score,
            COUNT(DISTINCT i.match_id)                                            AS matches,
            SUM(bs.fours)                                                         AS fours,
            SUM(bs.sixes)                                                         AS sixes,
            ROUND(SUM(bs.runs) * 100.0 / NULLIF(SUM(bs.balls), 0), 2)            AS strike_rate,
            ROUND(SUM(bs.runs) / NULLIF(COUNT(bs.player_id), 0), 2)              AS batting_avg
        FROM Batting_Score bs
        JOIN Innings  i ON i.innings_id  = bs.innings_id
        JOIN Matches  m ON m.match_id    = i.match_id
        JOIN Player   p ON p.player_id   = bs.player_id
        JOIN Contract c ON c.player_id   = bs.player_id AND c.season_no = %s
        JOIN Team     t ON t.team_id     = c.team_id
        WHERE m.season_no = %s
        GROUP BY p.player_id, p.name, p.nationality, p.profile_image, t.name, t.short_name
        ORDER BY total_runs DESC
        LIMIT %s
    """, (season_no, season_no, limit))
    return jsonify(rows)


# GET /api/seasons/<no>/top-bowlers?limit=10
@seasons_bp.route("/<int:season_no>/top-bowlers", methods=["GET"])
def top_bowlers(season_no):
    limit = int(request.args.get("limit", 10))
    rows = query("""
        SELECT
            p.player_id,
            p.name,
            p.nationality,
            p.profile_image,
            t.name       AS team_name,
            t.short_name,
            SUM(bw.wickets)                                                       AS total_wickets,
            SUM(bw.overs)                                                         AS total_overs,
            SUM(bw.runs_conceded)                                                 AS runs_conceded,
            COUNT(DISTINCT i.match_id)                                            AS matches,
            ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.overs), 0), 2)           AS economy,
            ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.wickets), 0), 2)         AS bowling_avg
        FROM Bowling_Score bw
        JOIN Innings  i ON i.innings_id  = bw.innings_id
        JOIN Matches  m ON m.match_id    = i.match_id
        JOIN Player   p ON p.player_id   = bw.player_id
        JOIN Contract c ON c.player_id   = bw.player_id AND c.season_no = %s
        JOIN Team     t ON t.team_id     = c.team_id
        WHERE m.season_no = %s
        GROUP BY p.player_id, p.name, p.nationality, p.profile_image, t.name, t.short_name
        ORDER BY total_wickets DESC
        LIMIT %s
    """, (season_no, season_no, limit))
    return jsonify(rows)


# POST /api/seasons/<no>/finalize
@seasons_bp.route("/<int:season_no>/finalize", methods=["POST"])
def finalize(season_no):
    results = call_procedure("finalize_season_winner", (season_no,))
    msg = results[0][0] if results and results[0] else {"result": "done"}
    return jsonify(msg)


# POST /api/seasons/<no>/update-nrr
@seasons_bp.route("/<int:season_no>/update-nrr", methods=["POST"])
def update_nrr(season_no):
    results = call_procedure("update_nrr", (season_no,))
    msg = results[0][0] if results and results[0] else {"result": "NRR updated"}
    return jsonify(msg)
