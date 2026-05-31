from flask import Blueprint, jsonify, request, current_app
from db import query, execute, get_connection
from werkzeug.security import generate_password_hash, check_password_hash
import secrets

admin_bp = Blueprint("admin", __name__)

# ── helper: verify session, return admin dict or None ─────────
def verify_session(session_id):
    if not session_id:
        return None
    row = query("""
        SELECT a.admin_id, a.username, a.role
        FROM Admin_Session s JOIN Admin a ON a.admin_id=s.admin_id
        WHERE s.session_id=%s AND s.expires_at>NOW() AND a.is_active=1
        LIMIT 1
    """, (session_id,), fetchone=True)
    if row:
        execute("UPDATE Admin_Session SET expires_at=DATE_ADD(NOW(),INTERVAL 8 HOUR) WHERE session_id=%s", (session_id,))
    return row

def audit(admin, action, table, record_id, note, old=None, new=None):
    execute("""
        INSERT INTO Audit_Log (admin_id,admin_name,action,table_name,record_id,old_values,new_values,note)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
    """, (admin["admin_id"], admin["username"], action, table, str(record_id), old, new, note))


# ═══════════════════════════════════════════════
# AUTH
# ═══════════════════════════════════════════════

@admin_bp.route("/login", methods=["POST"])
def login():
    """Login — rate-limited to 10 attempts / minute per IP."""
    limiter = current_app.limiter
    limiter.limit("10 per minute")(lambda: None)()   # apply limit inline
    try:
        d = request.get_json() or {}
        username = d.get("username", "").strip()
        password = d.get("password", "")
        if not username or not password:
            return jsonify({"error": "Username and password are required"}), 400

        ip = request.remote_addr

        row = query(
            "SELECT admin_id, password_hash, role, is_active FROM Admin WHERE username=%s",
            (username,), fetchone=True
        )
        # Use check_password_hash (bcrypt-safe timing) — never compare raw hashes
        if not row or not check_password_hash(row["password_hash"], password):
            return jsonify({"error": "Invalid username or password"}), 401
        if not row["is_active"]:
            return jsonify({"error": "Account disabled"}), 403

        token = secrets.token_hex(32)

        try:
            execute(
                "INSERT INTO Admin_Session (session_id,admin_id,expires_at,ip_address) VALUES (%s,%s,DATE_ADD(NOW(),INTERVAL 8 HOUR),%s)",
                (token, row["admin_id"], ip)
            )
        except Exception:
            execute(
                "INSERT INTO Admin_Session (session_id,admin_id,expires_at) VALUES (%s,%s,DATE_ADD(NOW(),INTERVAL 8 HOUR))",
                (token, row["admin_id"])
            )

        try:
            execute("UPDATE Admin SET last_login=NOW() WHERE admin_id=%s", (row["admin_id"],))
        except Exception:
            pass

        try:
            execute(
                "INSERT INTO Audit_Log (admin_id,admin_name,action,table_name,note,ip_address) VALUES (%s,%s,'LOGIN','Admin','Login',%s)",
                (row["admin_id"], username, ip)
            )
        except Exception:
            try:
                execute(
                    "INSERT INTO Audit_Log (admin_id,admin_name,action,table_name,note) VALUES (%s,%s,'LOGIN','Admin','Login')",
                    (row["admin_id"], username)
                )
            except Exception:
                pass

        return jsonify({"session_id": token, "role": row["role"], "username": username})

    except Exception as e:
        return jsonify({"error": f"Login failed: {str(e)}"}), 500


@admin_bp.route("/logout", methods=["POST"])
def logout():
    sid = (request.get_json() or {}).get("session_id", "")
    admin = verify_session(sid)
    execute("DELETE FROM Admin_Session WHERE session_id=%s", (sid,))
    if admin:
        audit(admin, "LOGOUT", "Admin", admin["admin_id"], "Logout")
    return jsonify({"message": "Logged out"})


@admin_bp.route("/me", methods=["GET"])
def me():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    return jsonify(admin)


# ═══════════════════════════════════════════════
# PLAYERS
# ═══════════════════════════════════════════════

@admin_bp.route("/players", methods=["GET"])
def admin_get_players():
    sid = request.headers.get("X-Session-Id", "")
    if not verify_session(sid):
        return jsonify({"error": "Unauthorized"}), 401
    rows = query("SELECT * FROM Player ORDER BY name")
    return jsonify(rows)


@admin_bp.route("/players", methods=["POST"])
def admin_add_player():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(player_id),0)+1 AS nid FROM Player", fetchone=True) or {}).get("nid", 1)
    execute("""
        INSERT INTO Player (player_id,name,age,role,jersey_no,debut_year,nationality,
                            batting_style,bowling_style,profile_image,is_active)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,1)
    """, (next_id, d.get("name"), d.get("age"), d.get("role"), d.get("jersey_no"),
          d.get("debut_year"), d.get("nationality"), d.get("batting_style"),
          d.get("bowling_style"), d.get("profile_image")))
    audit(admin, "INSERT", "Player", next_id, f"Added player: {d.get('name')}", new=str(d))
    return jsonify({"message": "Player added", "player_id": next_id}), 201


@admin_bp.route("/players/<int:pid>", methods=["PUT"])
def admin_update_player(pid):
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    old = query("SELECT * FROM Player WHERE player_id=%s", (pid,), fetchone=True)
    fields = ["name","age","role","jersey_no","debut_year","nationality",
              "batting_style","bowling_style","profile_image","is_active"]
    updates = {f: d[f] for f in fields if f in d}
    if not updates:
        return jsonify({"error": "No fields to update"}), 400
    set_clause = ", ".join(f"{k}=%s" for k in updates)
    execute(f"UPDATE Player SET {set_clause} WHERE player_id=%s", list(updates.values()) + [pid])
    audit(admin, "UPDATE", "Player", pid, f"Updated player {pid}", old=str(old), new=str(updates))
    return jsonify({"message": "Player updated"})


@admin_bp.route("/players/<int:pid>", methods=["DELETE"])
def admin_delete_player(pid):
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    execute("UPDATE Player SET is_active=0 WHERE player_id=%s", (pid,))
    audit(admin, "DELETE", "Player", pid, f"Deactivated player {pid}")
    return jsonify({"message": "Player deactivated"})


# ═══════════════════════════════════════════════
# TEAMS
# ═══════════════════════════════════════════════

@admin_bp.route("/teams", methods=["GET"])
def admin_get_teams():
    sid = request.headers.get("X-Session-Id", "")
    if not verify_session(sid):
        return jsonify({"error": "Unauthorized"}), 401
    rows = query("SELECT t.*,o.name AS owner_name FROM Team t LEFT JOIN Owner o ON o.owner_id=t.owner_id ORDER BY t.name")
    return jsonify(rows)


@admin_bp.route("/teams", methods=["POST"])
def admin_add_team():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(team_id),0)+1 AS nid FROM Team", fetchone=True) or {}).get("nid", 1)
    execute("""
        INSERT INTO Team (team_id,name,short_name,slogan,trophies,sponsor,home_ground,city,logo_url,owner_id,is_active)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,1)
    """, (next_id, d.get("name"), d.get("short_name"), d.get("slogan"), d.get("trophies", 0),
          d.get("sponsor"), d.get("home_ground"), d.get("city"), d.get("logo_url"), d.get("owner_id")))
    audit(admin, "INSERT", "Team", next_id, f"Added team: {d.get('name')}", new=str(d))
    return jsonify({"message": "Team added", "team_id": next_id}), 201


@admin_bp.route("/teams/<int:tid>", methods=["PUT"])
def admin_update_team(tid):
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    old = query("SELECT * FROM Team WHERE team_id=%s", (tid,), fetchone=True)
    fields = ["name","short_name","slogan","trophies","sponsor","home_ground","city","logo_url","owner_id","is_active"]
    updates = {f: d[f] for f in fields if f in d}
    if not updates:
        return jsonify({"error": "No fields to update"}), 400
    set_clause = ", ".join(f"{k}=%s" for k in updates)
    execute(f"UPDATE Team SET {set_clause} WHERE team_id=%s", list(updates.values()) + [tid])
    audit(admin, "UPDATE", "Team", tid, f"Updated team {tid}", old=str(old), new=str(updates))
    return jsonify({"message": "Team updated"})


# ═══════════════════════════════════════════════
# SEASONS
# ═══════════════════════════════════════════════

@admin_bp.route("/seasons", methods=["POST"])
def admin_add_season():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    execute("""
        INSERT INTO Season (season_no,year,sponsor,host_country,total_matches)
        VALUES (%s,%s,%s,%s,%s)
    """, (d.get("season_no"), d.get("year"), d.get("sponsor"),
          d.get("host_country", "India"), d.get("total_matches")))
    audit(admin, "INSERT", "Season", d.get("season_no"), f"Created season {d.get('season_no')}")
    return jsonify({"message": "Season created"}), 201


# ═══════════════════════════════════════════════
# CONTRACTS
# ═══════════════════════════════════════════════

@admin_bp.route("/contracts", methods=["GET"])
def admin_get_contracts():
    sid = request.headers.get("X-Session-Id", "")
    if not verify_session(sid):
        return jsonify({"error": "Unauthorized"}), 401
    season = request.args.get("season")
    team   = request.args.get("team")
    sql = """
        SELECT c.*, p.name AS player_name, p.role, t.name AS team_name, t.short_name
        FROM Contract c
        JOIN Player p ON p.player_id=c.player_id
        JOIN Team   t ON t.team_id=c.team_id
        WHERE 1=1
    """
    params = []
    if season: sql += " AND c.season_no=%s"; params.append(season)
    if team:   sql += " AND c.team_id=%s";   params.append(team)
    sql += " ORDER BY c.season_no DESC, t.name, p.name"
    return jsonify(query(sql, params))


@admin_bp.route("/contracts", methods=["POST"])
def admin_add_contract():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    if not all(k in d for k in ("team_id", "player_id", "season_no")):
        return jsonify({"error": "team_id, player_id and season_no are required"}), 400
    execute("""
        INSERT INTO Contract (team_id,player_id,season_no,salary)
        VALUES (%s,%s,%s,%s)
        ON DUPLICATE KEY UPDATE salary=%s
    """, (d["team_id"], d["player_id"], d["season_no"], d.get("salary"), d.get("salary")))
    audit(admin, "INSERT", "Contract", f"{d['team_id']}-{d['player_id']}-{d['season_no']}",
          "Contract assigned", new=str(d))
    return jsonify({"message": "Contract saved"}), 201


@admin_bp.route("/contracts", methods=["DELETE"])
def admin_delete_contract():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    if not all(k in d for k in ("team_id", "player_id", "season_no")):
        return jsonify({"error": "team_id, player_id and season_no are required"}), 400
    execute("DELETE FROM Contract WHERE team_id=%s AND player_id=%s AND season_no=%s",
            (d["team_id"], d["player_id"], d["season_no"]))
    audit(admin, "DELETE", "Contract", f"{d['team_id']}-{d['player_id']}-{d['season_no']}", "Contract removed")
    return jsonify({"message": "Contract removed"})


# ═══════════════════════════════════════════════
# MATCHES
# ═══════════════════════════════════════════════

@admin_bp.route("/matches", methods=["POST"])
def admin_add_match():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(match_id),0)+1 AS nid FROM Matches", fetchone=True) or {}).get("nid", 1)
    execute("""
        INSERT INTO Matches (match_id,season_no,match_no,match_type,match_date,team1,team2,winner,venue)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)
    """, (next_id, d.get("season_no"), d.get("match_no"), d.get("match_type", "League"),
          d.get("match_date"), d.get("team1"), d.get("team2"), d.get("winner"), d.get("venue")))
    audit(admin, "INSERT", "Matches", next_id, f"Scheduled match #{next_id}", new=str(d))
    return jsonify({"message": "Match added", "match_id": next_id}), 201


@admin_bp.route("/matches/<int:mid>", methods=["PUT"])
def admin_update_match(mid):
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    old = query("SELECT * FROM Matches WHERE match_id=%s", (mid,), fetchone=True)
    fields = ["winner", "match_date", "match_type", "venue"]
    updates = {f: d[f] for f in fields if f in d}
    if updates:
        sc = ", ".join(f"{k}=%s" for k in updates)
        execute(f"UPDATE Matches SET {sc} WHERE match_id=%s", list(updates.values()) + [mid])

    if any(k in d for k in ["toss_winner","decision","win_by_runs","win_by_wickets","player_of_match"]):
        sno = (query("SELECT season_no FROM Matches WHERE match_id=%s", (mid,), fetchone=True) or {}).get("season_no")
        execute("""
            INSERT INTO Match_Summary (match_id,season_no,toss_winner,decision,win_by_runs,win_by_wickets,player_of_match)
            VALUES (%s,%s,%s,%s,%s,%s,%s)
            ON DUPLICATE KEY UPDATE
                toss_winner=%s, decision=%s, win_by_runs=%s, win_by_wickets=%s, player_of_match=%s
        """, (mid, sno, d.get("toss_winner"), d.get("decision"), d.get("win_by_runs"),
              d.get("win_by_wickets"), d.get("player_of_match"),
              d.get("toss_winner"), d.get("decision"), d.get("win_by_runs"),
              d.get("win_by_wickets"), d.get("player_of_match")))
    audit(admin, "UPDATE", "Matches", mid, f"Updated match {mid}", old=str(old), new=str(d))
    return jsonify({"message": "Match updated"})


# ═══════════════════════════════════════════════
# INNINGS & SCORES
# ═══════════════════════════════════════════════

@admin_bp.route("/innings", methods=["POST"])
def admin_add_innings():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(innings_id),0)+1 AS nid FROM Innings", fetchone=True) or {}).get("nid", 1)
    sno = (query("SELECT season_no FROM Matches WHERE match_id=%s", (d.get("match_id"),), fetchone=True) or {}).get("season_no")
    execute("""
        INSERT INTO Innings (innings_id,match_id,season_no,innings_no,batting_team,runs,wickets,overs,extras)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)
    """, (next_id, d.get("match_id"), sno, d.get("innings_no"), d.get("batting_team"),
          d.get("runs", 0), d.get("wickets", 0), d.get("overs", 0), d.get("extras", 0)))
    audit(admin, "INSERT", "Innings", next_id, f"Added innings for match {d.get('match_id')}")
    return jsonify({"message": "Innings added", "innings_id": next_id}), 201


@admin_bp.route("/batting-score", methods=["POST"])
def admin_add_batting():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    execute("""
        INSERT INTO Batting_Score (innings_id,player_id,runs,balls,fours,sixes,is_out,dismissal)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
        ON DUPLICATE KEY UPDATE runs=%s,balls=%s,fours=%s,sixes=%s,is_out=%s,dismissal=%s
    """, (d["innings_id"], d["player_id"], d.get("runs",0), d.get("balls",0),
          d.get("fours",0), d.get("sixes",0), d.get("is_out",0), d.get("dismissal"),
          d.get("runs",0), d.get("balls",0), d.get("fours",0), d.get("sixes",0),
          d.get("is_out",0), d.get("dismissal")))
    audit(admin, "INSERT", "Batting_Score", f"{d['innings_id']}-{d['player_id']}", "Batting score saved")
    return jsonify({"message": "Batting score saved"})


@admin_bp.route("/bowling-score", methods=["POST"])
def admin_add_bowling():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    execute("""
        INSERT INTO Bowling_Score (innings_id,player_id,overs,maidens,wickets,runs_conceded,wides,no_balls)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
        ON DUPLICATE KEY UPDATE overs=%s,maidens=%s,wickets=%s,runs_conceded=%s,wides=%s,no_balls=%s
    """, (d["innings_id"], d["player_id"], d.get("overs",0), d.get("maidens",0),
          d.get("wickets",0), d.get("runs_conceded",0), d.get("wides",0), d.get("no_balls",0),
          d.get("overs",0), d.get("maidens",0), d.get("wickets",0),
          d.get("runs_conceded",0), d.get("wides",0), d.get("no_balls",0)))
    audit(admin, "INSERT", "Bowling_Score", f"{d['innings_id']}-{d['player_id']}", "Bowling score saved")
    return jsonify({"message": "Bowling score saved"})


# ═══════════════════════════════════════════════
# AWARDS
# ═══════════════════════════════════════════════

@admin_bp.route("/awards", methods=["GET"])
def admin_get_awards():
    sid = request.headers.get("X-Session-Id", "")
    if not verify_session(sid):
        return jsonify({"error": "Unauthorized"}), 401
    rows = query("""
        SELECT a.*,p.name AS player_name,t.name AS team_name
        FROM Awards a
        JOIN Player p ON p.player_id=a.player_id
        LEFT JOIN Contract c ON c.player_id=a.player_id AND c.season_no=a.season_no
        LEFT JOIN Team t ON t.team_id=c.team_id
        ORDER BY a.season_no DESC,a.award_name
    """)
    return jsonify(rows)


@admin_bp.route("/awards", methods=["POST"])
def admin_add_award():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(award_id),0)+1 AS nid FROM Awards", fetchone=True) or {}).get("nid", 1)
    execute("""
        INSERT INTO Awards (award_id,award_name,player_id,season_no)
        VALUES (%s,%s,%s,%s)
        ON DUPLICATE KEY UPDATE player_id=%s
    """, (next_id, d.get("award_name"), d.get("player_id"), d.get("season_no"), d.get("player_id")))
    audit(admin, "INSERT", "Awards", next_id, f"Award: {d.get('award_name')} → player {d.get('player_id')}", new=str(d))
    return jsonify({"message": "Award assigned", "award_id": next_id}), 201


@admin_bp.route("/awards/<int:aid>", methods=["DELETE"])
def admin_delete_award(aid):
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    execute("DELETE FROM Awards WHERE award_id=%s", (aid,))
    audit(admin, "DELETE", "Awards", aid, "Award removed")
    return jsonify({"message": "Award removed"})


# ═══════════════════════════════════════════════
# STAFF
# ═══════════════════════════════════════════════

@admin_bp.route("/staff", methods=["POST"])
def admin_add_staff():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(staff_id),0)+1 AS nid FROM Staff", fetchone=True) or {}).get("nid", 1)
    execute("""
        INSERT INTO Staff (staff_id,team_id,name,salary,age,nationality,position,is_active)
        VALUES (%s,%s,%s,%s,%s,%s,%s,1)
    """, (next_id, d.get("team_id"), d.get("name"), d.get("salary"),
          d.get("age"), d.get("nationality"), d.get("position")))
    audit(admin, "INSERT", "Staff", next_id, f"Added staff: {d.get('name')}")
    return jsonify({"message": "Staff added", "staff_id": next_id}), 201


@admin_bp.route("/staff/<int:sid_>", methods=["DELETE"])
def admin_delete_staff(sid_):
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    execute("UPDATE Staff SET is_active=0 WHERE staff_id=%s", (sid_,))
    audit(admin, "DELETE", "Staff", sid_, "Staff deactivated")
    return jsonify({"message": "Staff deactivated"})


# ═══════════════════════════════════════════════
# OWNERS
# ═══════════════════════════════════════════════

@admin_bp.route("/owners", methods=["GET"])
def admin_get_owners():
    sid = request.headers.get("X-Session-Id", "")
    if not verify_session(sid):
        return jsonify({"error": "Unauthorized"}), 401
    return jsonify(query("SELECT * FROM Owner ORDER BY name"))


@admin_bp.route("/owners", methods=["POST"])
def admin_add_owner():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(owner_id),0)+1 AS nid FROM Owner", fetchone=True) or {}).get("nid", 1)
    execute("INSERT INTO Owner (owner_id,name,net_worth,currency,profession) VALUES (%s,%s,%s,%s,%s)",
            (next_id, d.get("name"), d.get("net_worth"), d.get("currency", "USD"), d.get("profession")))
    audit(admin, "INSERT", "Owner", next_id, f"Added owner: {d.get('name')}")
    return jsonify({"message": "Owner added", "owner_id": next_id}), 201


# ═══════════════════════════════════════════════
# STADIUMS
# ═══════════════════════════════════════════════

@admin_bp.route("/stadiums", methods=["GET"])
def admin_get_stadiums():
    sid = request.headers.get("X-Session-Id", "")
    if not verify_session(sid):
        return jsonify({"error": "Unauthorized"}), 401
    return jsonify(query("SELECT * FROM Stadium ORDER BY name"))


@admin_bp.route("/stadiums", methods=["POST"])
def admin_add_stadium():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    next_id = (query("SELECT COALESCE(MAX(stadium_id),0)+1 AS nid FROM Stadium", fetchone=True) or {}).get("nid", 1)
    execute("INSERT INTO Stadium (stadium_id,name,capacity,location,city,area,image_url) VALUES (%s,%s,%s,%s,%s,%s,%s)",
            (next_id, d.get("name"), d.get("capacity"), d.get("location"), d.get("city"), d.get("area"), d.get("image_url")))
    audit(admin, "INSERT", "Stadium", next_id, f"Added stadium: {d.get('name')}")
    return jsonify({"message": "Stadium added", "stadium_id": next_id}), 201


# ═══════════════════════════════════════════════
# AUDIT LOG
# ═══════════════════════════════════════════════

@admin_bp.route("/audit", methods=["GET"])
def admin_audit():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    if admin["role"] != "superadmin":
        return jsonify({"error": "Superadmin only"}), 403
    limit = int(request.args.get("limit", 100))
    table = request.args.get("table")
    if table:
        rows = query("SELECT * FROM Audit_Log WHERE table_name=%s ORDER BY created_at DESC LIMIT %s", (table, limit))
    else:
        rows = query("SELECT * FROM Audit_Log ORDER BY created_at DESC LIMIT %s", (limit,))
    return jsonify(rows)


# ═══════════════════════════════════════════════
# CHANGE PASSWORD
# ═══════════════════════════════════════════════

@admin_bp.route("/change-password", methods=["POST"])
def change_password():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin:
        return jsonify({"error": "Unauthorized"}), 401
    d = request.get_json() or {}
    old_pw = d.get("old_password", "")
    new_pw = d.get("new_password", "")
    if len(new_pw) < 8:
        return jsonify({"error": "New password must be at least 8 characters"}), 400

    row = query("SELECT password_hash FROM Admin WHERE admin_id=%s", (admin["admin_id"],), fetchone=True)
    if not row or not check_password_hash(row["password_hash"], old_pw):
        return jsonify({"error": "Incorrect current password"}), 400

    execute("UPDATE Admin SET password_hash=%s WHERE admin_id=%s",
            (generate_password_hash(new_pw), admin["admin_id"]))
    audit(admin, "UPDATE", "Admin", admin["admin_id"], "Password changed")
    return jsonify({"message": "Password updated"})


# ═══════════════════════════════════════════════
# ADMIN USERS (superadmin only)
# ═══════════════════════════════════════════════

@admin_bp.route("/users", methods=["GET"])
def admin_list_users():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin or admin["role"] != "superadmin":
        return jsonify({"error": "Superadmin only"}), 403
    rows = query("SELECT admin_id,username,role,is_active,last_login,created_at FROM Admin ORDER BY created_at")
    return jsonify(rows)


@admin_bp.route("/users", methods=["POST"])
def admin_create_user():
    sid = request.headers.get("X-Session-Id", "")
    admin = verify_session(sid)
    if not admin or admin["role"] != "superadmin":
        return jsonify({"error": "Superadmin only"}), 403
    d = request.get_json() or {}
    password = d.get("password", "")
    if len(password) < 8:
        return jsonify({"error": "Password must be at least 8 characters"}), 400
    execute("INSERT INTO Admin (username,password_hash,role) VALUES (%s,%s,%s)",
            (d.get("username"), generate_password_hash(password), d.get("role", "admin")))
    audit(admin, "INSERT", "Admin", d.get("username"), f"Created admin: {d.get('username')}")
    return jsonify({"message": "Admin user created"}), 201
