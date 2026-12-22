from flask import Blueprint, jsonify, request
from db import query, call_procedure, positive_int

seasons_bp = Blueprint("seasons", __name__)


# GET /api/seasons
@seasons_bp.route("/", methods=["GET"])
def get_seasons():
    rows = query("""
        SELECT
            s.*, (SELECT COUNT(*) FROM Matches m WHERE m.season_no=s.season_no) AS recorded_matches,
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
            s.*, (SELECT COUNT(*) FROM Matches m WHERE m.season_no=s.season_no) AS recorded_matches,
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
        SELECT *,matches_played AS matches FROM v_points_table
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
    return jsonify(query("""
        SELECT *,team_short_name AS short_name FROM v_batting_stats
        WHERE season_no=%s ORDER BY total_runs DESC,name,player_id LIMIT %s
    """,(season_no,positive_int("limit",10))))


# GET /api/seasons/<no>/top-bowlers?limit=10
@seasons_bp.route("/<int:season_no>/top-bowlers", methods=["GET"])
def top_bowlers(season_no):
    return jsonify(query("""
        SELECT *,team_short_name AS short_name FROM v_bowling_stats
        WHERE season_no=%s ORDER BY total_wickets DESC,name,player_id LIMIT %s
    """,(season_no,positive_int("limit",10))))


# POST /api/seasons/<no>/finalize
@seasons_bp.route("/<int:season_no>/finalize", methods=["POST"])
def finalize(season_no):
    from routes.admin import verify_session
    if not verify_session(request.headers.get("X-Session-Id")):
        return jsonify(error="Unauthorized"), 401
    results = call_procedure("finalize_season_winner", (season_no,))
    msg = results[0][0] if results and results[0] else {"result": "done"}
    return jsonify(msg)


# POST /api/seasons/<no>/update-nrr
@seasons_bp.route("/<int:season_no>/update-nrr", methods=["POST"])
def update_nrr(season_no):
    results = call_procedure("update_nrr", (season_no,))
    msg = results[0][0] if results and results[0] else {"result": "NRR updated"}
    return jsonify(msg)
