from flask import Flask, jsonify, send_from_directory
from flask_cors import CORS
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address
from dotenv import load_dotenv
import os
load_dotenv()

from routes.teams   import teams_bp
from routes.players import players_bp
from routes.matches import matches_bp
from routes.seasons import seasons_bp
from routes.stats   import stats_bp
from routes.admin   import admin_bp

app = Flask(__name__)

# ── CORS ──────────────────────────────────────────────────────
# Restrict to localhost in dev; set ALLOWED_ORIGIN in production .env
ALLOWED_ORIGIN = os.getenv("ALLOWED_ORIGIN", "http://localhost:5000")
CORS(app,
     resources={r"/api/*": {"origins": [ALLOWED_ORIGIN, "null"]}},
     allow_headers=["Content-Type", "X-Session-Id"],
     methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
     supports_credentials=False)

# ── Rate limiter ───────────────────────────────────────────────
limiter = Limiter(
    get_remote_address,
    app=app,
    default_limits=[],          # no global limit; applied per-route
    storage_uri="memory://"
)

# ── Blueprints ─────────────────────────────────────────────────
app.register_blueprint(teams_bp,   url_prefix="/api/teams")
app.register_blueprint(players_bp, url_prefix="/api/players")
app.register_blueprint(matches_bp, url_prefix="/api/matches")
app.register_blueprint(seasons_bp, url_prefix="/api/seasons")
app.register_blueprint(stats_bp,   url_prefix="/api/stats")
app.register_blueprint(admin_bp,   url_prefix="/api/admin")

# Expose limiter on app so blueprints can use it
app.limiter = limiter

# ── One-time admin setup ───────────────────────────────────────
@app.route("/api/setup-admin")
def setup_admin():
    """Creates Admin, Admin_Session, Audit_Log tables and default admin user."""
    from db import get_connection
    from werkzeug.security import generate_password_hash
    results = []
    try:
        conn = get_connection()
        cursor = conn.cursor()

        cursor.execute("""
            CREATE TABLE IF NOT EXISTS Admin (
                admin_id      INT AUTO_INCREMENT PRIMARY KEY,
                username      VARCHAR(50) NOT NULL UNIQUE,
                password_hash VARCHAR(256) NOT NULL,
                role          ENUM('admin','superadmin') DEFAULT 'admin',
                is_active     TINYINT(1) DEFAULT 1,
                last_login    DATETIME DEFAULT NULL,
                created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
        results.append("Admin table: OK")

        cursor.execute("""
            CREATE TABLE IF NOT EXISTS Admin_Session (
                session_id VARCHAR(64) PRIMARY KEY,
                admin_id   INT NOT NULL,
                expires_at DATETIME NOT NULL,
                ip_address VARCHAR(45) DEFAULT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (admin_id) REFERENCES Admin(admin_id) ON DELETE CASCADE
            )
        """)
        results.append("Admin_Session table: OK")

        cursor.execute("""
            CREATE TABLE IF NOT EXISTS Audit_Log (
                log_id     INT AUTO_INCREMENT PRIMARY KEY,
                admin_id   INT,
                admin_name VARCHAR(50),
                action     VARCHAR(20) NOT NULL,
                table_name VARCHAR(50),
                record_id  VARCHAR(50) DEFAULT NULL,
                old_values TEXT DEFAULT NULL,
                new_values TEXT DEFAULT NULL,
                note       TEXT DEFAULT NULL,
                ip_address VARCHAR(45) DEFAULT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (admin_id) REFERENCES Admin(admin_id) ON DELETE SET NULL
            )
        """)
        results.append("Audit_Log table: OK")

        # Default admin — bcrypt hash, CHANGE PASSWORD AFTER FIRST LOGIN
        pw_hash = generate_password_hash("admin123")
        cursor.execute("""
            INSERT IGNORE INTO Admin (username, password_hash, role)
            VALUES (%s, %s, 'superadmin')
        """, ("admin", pw_hash))
        conn.commit()

        cursor.execute("SELECT admin_id, username, role FROM Admin")
        admins = cursor.fetchall()
        results.append(f"Admin users: {admins}")

        cursor.close()
        conn.close()
        return jsonify({"status": "success", "steps": results})
    except Exception as e:
        return jsonify({"status": "error", "error": str(e), "steps": results}), 500


# ── Health check ───────────────────────────────────────────────
@app.route("/api/health")
def health():
    from db import get_connection
    try:
        conn = get_connection(); conn.close(); db_status = "connected"
    except Exception as e:
        db_status = f"error: {str(e)}"
    return jsonify({"status": "ok", "database": os.getenv("DB_NAME"), "db_status": db_status})


# ── Error handlers ─────────────────────────────────────────────
@app.errorhandler(404)
def not_found(e):
    return jsonify({"error": "Route not found"}), 404

@app.errorhandler(429)
def rate_limited(e):
    return jsonify({"error": "Too many requests. Please slow down."}), 429

@app.errorhandler(500)
def server_error(e):
    return jsonify({"error": "Internal server error"}), 500


# ── Serve dashboard ────────────────────────────────────────────
@app.route("/")
@app.route("/dashboard")
def serve_dashboard():
    """Serve the IPL dashboard HTML — http://localhost:5000/"""
    base_dir = os.path.dirname(os.path.abspath(__file__))
    return send_from_directory(base_dir, "ipl_dashboard.html")


if __name__ == "__main__":
    port = int(os.getenv("PORT", 10000))
    debug = os.getenv("FLASK_DEBUG", "0") == "1"

    print(f"\n  IPL Dashboard → http://localhost:{port}/")
    print(f"  IPL API       → http://localhost:{port}/api/health\n")

    app.run(
        host="0.0.0.0",
        port=port,
        debug=debug
    )
