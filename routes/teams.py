from flask import Blueprint, jsonify, request
from db import query

teams_bp = Blueprint("teams", __name__)


# GET /api/teams
@teams_bp.route("/", methods=["GET"])
def get_teams():
    rows = query("""
        SELECT t.*, o.name AS owner_name
        FROM Team t
        LEFT JOIN Owner o ON o.owner_id = t.owner_id
        WHERE t.is_active = 1
        ORDER BY t.name
    """)
    return jsonify(rows)


# GET /api/teams/<id>
@teams_bp.route("/<int:team_id>", methods=["GET"])
def get_team(team_id):
    row = query("""
        SELECT t.*, o.name AS owner_name, o.profession AS owner_profession
        FROM Team t
        LEFT JOIN Owner o ON o.owner_id = t.owner_id
        WHERE t.team_id = %s
    """, (team_id,), fetchone=True)
    if not row:
        return jsonify({"error": "Team not found"}), 404
    return jsonify(row)


# GET /api/teams/<id>/squad?season=17
@teams_bp.route("/<int:team_id>/squad", methods=["GET"])
def get_squad(team_id):
    season = request.args.get("season") or query("SELECT MAX(season_no) AS n FROM Contract WHERE team_id=%s",(team_id,),True)["n"]
    rows = query("""
        SELECT * FROM v_team_squad
        WHERE team_id = %s AND season_no = %s
        ORDER BY role, player_name
    """, (team_id, season))
    return jsonify(rows)


# GET /api/teams/<id>/staff
@teams_bp.route("/<int:team_id>/staff", methods=["GET"])
def get_staff(team_id):
    rows = query("""
        SELECT * FROM Staff
        WHERE team_id = %s AND is_active = 1
        ORDER BY position
    """, (team_id,))
    return jsonify(rows)


# GET /api/teams/<id>/stats?season=17
@teams_bp.route("/<int:team_id>/stats", methods=["GET"])
def get_team_stats(team_id):
    season = request.args.get("season") or query("SELECT MAX(season_no) AS n FROM Contract WHERE team_id=%s",(team_id,),True)["n"]
    row = query("""
        SELECT *,matches_played AS matches FROM v_points_table
        WHERE team_id = %s AND season_no = %s
    """, (team_id, season), fetchone=True)
    return jsonify(row or {})
