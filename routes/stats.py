from flask import Blueprint, jsonify, request
from db import query, positive_int

stats_bp = Blueprint("stats", __name__)


# GET /api/stats/batting?season=17&limit=20
@stats_bp.route("/batting", methods=["GET"])
def batting_stats():
    season = request.args.get("season")
    limit  = positive_int("limit", 50)

    if season:
        rows = query("""
            SELECT
                p.player_id, p.name, p.nationality, p.profile_image,
                t.name AS team_name, t.short_name, t.logo_url AS team_logo,
                SUM(bs.runs)                                                       AS total_runs,
                MAX(bs.runs)                                                       AS highest_score,
                SUM(bs.balls)                                                      AS total_balls,
                SUM(bs.fours)                                                      AS fours,
                SUM(bs.sixes)                                                      AS sixes,
                COUNT(DISTINCT i.match_id)                                         AS matches,
                ROUND(SUM(bs.runs)*100.0/NULLIF(SUM(bs.balls),0),2)               AS strike_rate,
                ROUND(SUM(bs.runs)/NULLIF(SUM(bs.is_out),0),2)               AS batting_avg,
                SUM(CASE WHEN bs.runs>=50 AND bs.runs<100 THEN 1 ELSE 0 END)      AS fifties,
                SUM(CASE WHEN bs.runs>=100 THEN 1 ELSE 0 END)                     AS hundreds
            FROM Batting_Score bs
            JOIN Innings  i ON i.innings_id=bs.innings_id
            JOIN Matches  m ON m.match_id=i.match_id
            JOIN Player   p ON p.player_id=bs.player_id
            JOIN Contract c ON c.player_id=bs.player_id AND c.season_no=%s
            JOIN Team     t ON t.team_id=c.team_id
            WHERE m.season_no=%s
            GROUP BY p.player_id,p.name,p.nationality,p.profile_image,t.name,t.short_name,t.logo_url
            ORDER BY total_runs DESC,p.name,p.player_id LIMIT %s
        """, (season, season, limit))
    else:
        rows = query("""
            SELECT
                p.player_id, p.name, p.nationality, p.profile_image,
                t.name AS team_name, t.short_name, t.logo_url AS team_logo,
                SUM(bs.runs)                                                       AS total_runs,
                MAX(bs.runs)                                                       AS highest_score,
                SUM(bs.balls)                                                      AS total_balls,
                SUM(bs.fours)                                                      AS fours,
                SUM(bs.sixes)                                                      AS sixes,
                COUNT(DISTINCT i.match_id)                                         AS matches,
                ROUND(SUM(bs.runs)*100.0/NULLIF(SUM(bs.balls),0),2)               AS strike_rate,
                ROUND(SUM(bs.runs)/NULLIF(SUM(bs.is_out),0),2)               AS batting_avg,
                SUM(CASE WHEN bs.runs>=50 AND bs.runs<100 THEN 1 ELSE 0 END)      AS fifties,
                SUM(CASE WHEN bs.runs>=100 THEN 1 ELSE 0 END)                     AS hundreds
            FROM Batting_Score bs
            JOIN Innings  i ON i.innings_id=bs.innings_id
            JOIN Player   p ON p.player_id=bs.player_id
            LEFT JOIN (SELECT player_id,team_id,ROW_NUMBER() OVER(PARTITION BY player_id ORDER BY season_no DESC) AS rn FROM Contract) c ON c.player_id=p.player_id AND c.rn=1
            LEFT JOIN Team t ON t.team_id=c.team_id
            GROUP BY p.player_id,p.name,p.nationality,p.profile_image,t.name,t.short_name,t.logo_url
            ORDER BY total_runs DESC,p.name,p.player_id LIMIT %s
        """, (limit,))
    return jsonify(rows)


# GET /api/stats/bowling?season=17&limit=20
@stats_bp.route("/bowling", methods=["GET"])
def bowling_stats():
    season = request.args.get("season")
    limit  = positive_int("limit", 50)

    if season:
        rows = query("""
            SELECT
                p.player_id, p.name, p.nationality, p.profile_image,
                t.name AS team_name, t.short_name, t.logo_url AS team_logo,
                SUM(bw.wickets) AS total_wickets, show_overs(SUM(balls_in(bw.overs))) AS total_overs,
                SUM(bw.runs_conceded) AS runs_conceded,
                COUNT(DISTINCT i.match_id) AS matches,
                ROUND(6.0*SUM(bw.runs_conceded)/NULLIF(SUM(balls_in(bw.overs)),0),2) AS economy,
                ROUND(SUM(bw.runs_conceded)/NULLIF(SUM(bw.wickets),0),2) AS bowling_avg
            FROM Bowling_Score bw
            JOIN Innings  i ON i.innings_id=bw.innings_id
            JOIN Matches  m ON m.match_id=i.match_id
            JOIN Player   p ON p.player_id=bw.player_id
            JOIN Contract c ON c.player_id=bw.player_id AND c.season_no=%s
            JOIN Team     t ON t.team_id=c.team_id
            WHERE m.season_no=%s
            GROUP BY p.player_id,p.name,p.nationality,p.profile_image,t.name,t.short_name,t.logo_url
            ORDER BY total_wickets DESC,p.name,p.player_id LIMIT %s
        """, (season, season, limit))
    else:
        rows = query("""
            SELECT
                p.player_id, p.name, p.nationality, p.profile_image,
                t.name AS team_name, t.short_name, t.logo_url AS team_logo,
                SUM(bw.wickets) AS total_wickets, show_overs(SUM(balls_in(bw.overs))) AS total_overs,
                SUM(bw.runs_conceded) AS runs_conceded,
                COUNT(DISTINCT i.match_id) AS matches,
                ROUND(6.0*SUM(bw.runs_conceded)/NULLIF(SUM(balls_in(bw.overs)),0),2) AS economy,
                ROUND(SUM(bw.runs_conceded)/NULLIF(SUM(bw.wickets),0),2) AS bowling_avg
            FROM Bowling_Score bw
            JOIN Innings  i ON i.innings_id=bw.innings_id
            JOIN Player   p ON p.player_id=bw.player_id
            LEFT JOIN (SELECT player_id,team_id,ROW_NUMBER() OVER(PARTITION BY player_id ORDER BY season_no DESC) AS rn FROM Contract) c ON c.player_id=p.player_id AND c.rn=1
            LEFT JOIN Team t ON t.team_id=c.team_id
            GROUP BY p.player_id,p.name,p.nationality,p.profile_image,t.name,t.short_name,t.logo_url
            ORDER BY total_wickets DESC,p.name,p.player_id LIMIT %s
        """, (limit,))
    return jsonify(rows)


# GET /api/stats/awards?season=17
@stats_bp.route("/awards", methods=["GET"])
def awards():
    season = request.args.get("season")
    if season:
        rows = query("SELECT * FROM v_season_awards WHERE season_no=%s ORDER BY award_name", (season,))
    else:
        rows = query("SELECT * FROM v_season_awards ORDER BY season_no DESC, award_name")
    return jsonify(rows)


# GET /api/stats/milestones?season=17
@stats_bp.route("/milestones", methods=["GET"])
def milestones():
    season = request.args.get("season")

    if season:
        bat_rows = query("""
            SELECT p.player_id, p.name,
                   t.name AS team_name, t.short_name AS team_short, t.logo_url AS team_logo,
                   SUM(CASE WHEN bs.runs>=50 AND bs.runs<100 THEN 1 ELSE 0 END) AS fifties,
                   SUM(CASE WHEN bs.runs>=100 THEN 1 ELSE 0 END) AS hundreds
            FROM Batting_Score bs
            JOIN Player   p ON p.player_id=bs.player_id
            JOIN Innings  i ON i.innings_id=bs.innings_id
            JOIN Matches  m ON m.match_id=i.match_id
            JOIN Contract c ON c.player_id=bs.player_id AND c.season_no=%s
            JOIN Team     t ON t.team_id=c.team_id
            WHERE m.season_no=%s
            GROUP BY p.player_id,p.name,t.name,t.short_name,t.logo_url
            HAVING (fifties+hundreds)>0
            ORDER BY hundreds DESC, fifties DESC
        """, (season, season))

        bowl_rows = query("""
            SELECT p.player_id, p.name,
                   t.name AS team_name, t.short_name AS team_short, t.logo_url AS team_logo,
                   COUNT(*) AS five_wicket_hauls
            FROM Bowling_Score bw
            JOIN Player   p ON p.player_id=bw.player_id
            JOIN Innings  i ON i.innings_id=bw.innings_id
            JOIN Matches  m ON m.match_id=i.match_id
            JOIN Contract c ON c.player_id=bw.player_id AND c.season_no=%s
            JOIN Team     t ON t.team_id=c.team_id
            WHERE bw.wickets>=5 AND m.season_no=%s
            GROUP BY p.player_id,p.name,t.name,t.short_name,t.logo_url
            ORDER BY five_wicket_hauls DESC
        """, (season, season))
    else:
        bat_rows = query("""
            SELECT p.player_id, p.name,
                   t.name AS team_name, t.short_name AS team_short, t.logo_url AS team_logo,
                   SUM(CASE WHEN bs.runs>=50 AND bs.runs<100 THEN 1 ELSE 0 END) AS fifties,
                   SUM(CASE WHEN bs.runs>=100 THEN 1 ELSE 0 END) AS hundreds
            FROM Batting_Score bs
            JOIN Player p ON p.player_id=bs.player_id
            LEFT JOIN (SELECT player_id,team_id,ROW_NUMBER() OVER(PARTITION BY player_id ORDER BY season_no DESC) AS rn FROM Contract) c ON c.player_id=p.player_id AND c.rn=1
            LEFT JOIN Team t ON t.team_id=c.team_id
            GROUP BY p.player_id,p.name,t.name,t.short_name,t.logo_url
            HAVING (fifties+hundreds)>0
            ORDER BY hundreds DESC, fifties DESC
        """)
        bowl_rows = query("""
            SELECT p.player_id, p.name,
                   t.name AS team_name, t.short_name AS team_short, t.logo_url AS team_logo,
                   COUNT(*) AS five_wicket_hauls
            FROM Bowling_Score bw
            JOIN Player p ON p.player_id=bw.player_id
            LEFT JOIN (SELECT player_id,team_id,ROW_NUMBER() OVER(PARTITION BY player_id ORDER BY season_no DESC) AS rn FROM Contract) c ON c.player_id=p.player_id AND c.rn=1
            LEFT JOIN Team t ON t.team_id=c.team_id
            WHERE bw.wickets>=5
            GROUP BY p.player_id,p.name,t.name,t.short_name,t.logo_url
            ORDER BY five_wicket_hauls DESC
        """)

    return jsonify({"batting": bat_rows, "bowling": bowl_rows})


# GET /api/stats/head-to-head?team1=1&team2=2
@stats_bp.route("/head-to-head", methods=["GET"])
def head_to_head():
    t1 = request.args.get("team1")
    t2 = request.args.get("team2")
    if not t1 or not t2:
        return jsonify({"error": "Provide team1 and team2 query params"}), 400
    if t1 == t2:
        return jsonify({"error": "team1 and team2 must be different"}), 400

    matches = query("""
        SELECT m.match_id, m.match_date, m.season_no, m.match_type,
               t1.name AS team1_name, t1.short_name AS team1_short,
               t2.name AS team2_name, t2.short_name AS team2_short,
               tw.name AS winner_name, tw.short_name AS winner_short,
               st.name AS venue, st.city AS venue_city
        FROM Matches m
        JOIN Team    t1 ON t1.team_id=m.team1
        JOIN Team    t2 ON t2.team_id=m.team2
        LEFT JOIN Team   tw ON tw.team_id=m.winner
        LEFT JOIN Stadium st ON st.stadium_id=m.venue
        WHERE m.status<>'Scheduled' AND ((m.team1=%s AND m.team2=%s) OR (m.team1=%s AND m.team2=%s))
        ORDER BY m.match_date DESC
    """, (t1, t2, t2, t1))

    t1_info = query("SELECT team_id,name,short_name,logo_url,city FROM Team WHERE team_id=%s", (t1,), fetchone=True) or {}
    t2_info = query("SELECT team_id,name,short_name,logo_url,city FROM Team WHERE team_id=%s", (t2,), fetchone=True) or {}

    t1_name = t1_info.get("name", "")
    t2_name = t2_info.get("name", "")
    wins1   = sum(1 for r in matches if r.get("winner_name") == t1_name)
    wins2   = sum(1 for r in matches if r.get("winner_name") == t2_name)
    no_res  = len(matches) - wins1 - wins2

    return jsonify({
        "team1": t1_info, "team2": t2_info,
        "total": len(matches), "total_matches": len(matches),
        "wins_team1": wins1, "wins_team2": wins2,
        "team1_wins": wins1, "team2_wins": wins2,   # both aliases for frontend compatibility
        "no_result": no_res,
        "matches": matches,
        "recent_matches": matches[:5]
    })
