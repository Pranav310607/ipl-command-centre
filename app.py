import click
from db import execute, query
from werkzeug.security import generate_password_hash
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

app = Flask(__name__, static_folder=None)
origin = os.getenv("ALLOWED_ORIGIN")
if origin:
    CORS(app, resources={r"/api/*": {"origins": [origin]}},
         allow_headers=["Content-Type", "X-Session-Id"])

app.limiter = Limiter(get_remote_address, app=app, default_limits=[], storage_uri="memory://")
for resource, blueprint in [
    ("teams", teams_bp), ("players", players_bp), ("matches", matches_bp),
    ("seasons", seasons_bp), ("stats", stats_bp), ("admin", admin_bp),
]:
    app.register_blueprint(blueprint, url_prefix=f"/api/{resource}")


@app.cli.command("create-admin")
@click.argument("username")
@click.password_option()
def create_admin(username, password):
    """Create a local superadmin after importing admin_setup.sql."""
    if not 1 <= len(username.strip()) <= 50 or len(password) < 12:
        raise click.ClickException("Use a valid username and at least 12 password characters.")
    execute("INSERT INTO Admin (username, password_hash, role) VALUES (%s,%s,%s)",
            (username.strip(), generate_password_hash(password), "superadmin"))
    click.echo("Admin created.")


@app.get("/api/health")
def health():
    try:
        query("SELECT 1 FROM Team LIMIT 1", fetchone=True)
    except Exception:
        return jsonify(status="unavailable", db_status="disconnected",
                       error="Check MySQL settings and the IPL_DB import."), 503
    return jsonify(status="ok", database=os.getenv("DB_NAME", "IPL_DB"), db_status="connected")


@app.errorhandler(404)
def not_found(_error):
    return jsonify(error="Route not found"), 404


@app.errorhandler(429)
def rate_limited(_error):
    return jsonify(error="Too many requests. Please slow down."), 429


@app.errorhandler(500)
def server_error(_error):
    return jsonify(error="Internal server error"), 500


@app.get("/")
@app.get("/dashboard")
@app.get("/ipl_dashboard.html")
def serve_dashboard():
    return send_from_directory(app.root_path, "ipl_dashboard.html")


@app.get("/database")
@app.get("/database.html")
def database():
    return send_from_directory(app.root_path, "database.html")


@app.get("/<any('archive.js','scorebook.js','scorebook.css','stadium.svg'):asset>")
def asset_file(asset):
    return send_from_directory(app.root_path, asset)


if __name__ == "__main__":
    app.run(host=os.getenv("HOST", "127.0.0.1"), port=int(os.getenv("PORT", "5000")),
            debug=os.getenv("FLASK_DEBUG", "0") == "1")
