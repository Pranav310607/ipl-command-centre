# 🏏 IPL Command Centre

A full-stack **IPL (Indian Premier League) Analytics Dashboard** built with a **Flask REST API** backend, **MySQL** database, and a single-page HTML frontend. Manage teams, players, matches, seasons, stats, and admin users — all from one place.

---

## 📸 Project Overview

| Layer | Technology |
|-------|-----------|
| Backend | Python 3 + Flask |
| Database | MySQL (with Views & Stored Procedures) |
| Frontend | Single-page HTML dashboard (`ipl_dashboard.html`) |
| Auth | Session-based admin login with bcrypt password hashing |
| Rate Limiting | Flask-Limiter (10 login attempts/min per IP) |
| Security | CORS, Audit Logging, Session Expiry (8 hrs) |

---

## 📁 Project Structure

```
ipl_final/
├── app.py                  # Flask app entry point, blueprints, CORS, rate limiter
├── db.py                   # MySQL connection helper (query / call_procedure)
├── ipldb.sql               # Full database schema + seed data
├── admin_setup.sql         # Admin, Admin_Session, Audit_Log table setup
├── ipl_dashboard.html      # Single-page frontend dashboard
├── requirements.txt        # Python dependencies
├── .env.example            # Environment variable template
├── .gitignore              # Git ignore rules
└── routes/
    ├── __init__.py
    ├── teams.py            # /api/teams endpoints
    ├── players.py          # /api/players endpoints
    ├── matches.py          # /api/matches endpoints
    ├── seasons.py          # /api/seasons endpoints
    ├── stats.py            # /api/stats endpoints
    └── admin.py            # /api/admin endpoints (auth required)
```

---

## ⚙️ Setup & Installation

### Prerequisites
- Python 3.8+
- MySQL 8.0+
- pip

---

### Step 1 — Import the Database

```bash
mysql -u root -p < ipldb.sql
mysql -u root -p IPL_DB < admin_setup.sql
```

---

### Step 2 — Install Python Dependencies

```bash
pip install -r requirements.txt
```

---

### Step 3 — Configure Environment

```bash
cp .env.example .env
```

Edit `.env` with your credentials:

```env
DB_HOST=localhost
DB_PORT=3306
DB_USER=root
DB_PASSWORD=your_password_here
DB_NAME=IPL_DB
FLASK_ENV=development
FLASK_DEBUG=0
ALLOWED_ORIGIN=http://localhost:5000
PORT=5000
```

> ⚠️ **Never commit `.env` to version control** — it is already in `.gitignore`.

---

### Step 4 — Start the Server

```bash
python app.py
```

| URL | Description |
|-----|-------------|
| `http://localhost:5000/` | IPL Dashboard (HTML frontend) |
| `http://localhost:5000/api/health` | Health check |

---

### Step 5 — Initialize Admin Tables

Visit this URL once in your browser after starting the server:

```
http://localhost:5000/api/setup-admin
```

This creates the `Admin`, `Admin_Session`, and `Audit_Log` tables and sets up a default admin user.

> Default credentials — **username:** `admin` / **password:** `admin123`  
> ⚠️ Change this immediately after first login via the admin panel.

---

## 🔌 API Reference

### Health
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/health` | Server + DB connection check |

---

### Teams
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/teams` | All active teams |
| GET | `/api/teams/<id>` | Single team detail |
| GET | `/api/teams/<id>/squad?season=17` | Squad for a season |
| GET | `/api/teams/<id>/staff` | Coaching staff |
| GET | `/api/teams/<id>/stats?season=17` | Points table entry |

---

### Players
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/players` | All players — filter with `role`, `nationality`, `season`, `search` |
| GET | `/api/players/<id>` | Single player detail |
| GET | `/api/players/<id>/batting` | Career batting stats |
| GET | `/api/players/<id>/bowling` | Career bowling stats |
| GET | `/api/players/<id>/career` | Full career statistics |
| GET | `/api/players/<id>/matches` | Match history |
| GET | `/api/players/<id>/team?season=17` | Team for a given season |
| POST | `/api/players/sync-stats/<id>` | Recalculate career stats |

---

### Matches
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/matches?season=17` | All matches — filter with `season`, `team`, `type` |
| GET | `/api/matches/<id>` | Match header |
| GET | `/api/matches/<id>/summary` | Toss, player of match, win margin |
| GET | `/api/matches/<id>/scorecard` | Full scorecard (stored procedure) |
| GET | `/api/matches/<id>/innings` | Innings summary |
| GET | `/api/matches/<id>/innings/<no>/batting` | Batting scorecard |
| GET | `/api/matches/<id>/innings/<no>/bowling` | Bowling scorecard |

---

### Seasons
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/seasons` | All seasons |
| GET | `/api/seasons/<no>` | Season detail |
| GET | `/api/seasons/<no>/standings` | Points table |
| GET | `/api/seasons/<no>/matches` | All matches in season |
| GET | `/api/seasons/<no>/awards` | Awards |
| GET | `/api/seasons/<no>/top-batsmen?limit=10` | Orange cap leaderboard |
| GET | `/api/seasons/<no>/top-bowlers?limit=10` | Purple cap leaderboard |
| POST | `/api/seasons/<no>/finalize` | Finalize season winner |
| POST | `/api/seasons/<no>/update-nrr` | Recalculate NRR |

---

### Stats
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/stats/batting?season=17&limit=20` | Batting leaderboard |
| GET | `/api/stats/bowling?season=17&limit=20` | Bowling leaderboard |
| GET | `/api/stats/awards?season=17` | Awards list |
| GET | `/api/stats/milestones?season=17` | 50s, 100s, 5-wicket hauls |
| GET | `/api/stats/head-to-head?team1=1&team2=2` | Head-to-head record |

---

### Admin *(requires `X-Session-Id` header after login)*
| Method | Route | Description |
|--------|-------|-------------|
| POST | `/api/admin/login` | Login (rate limited: 10/min per IP) |
| POST | `/api/admin/logout` | Logout |
| GET | `/api/admin/me` | Current session info |
| POST | `/api/admin/change-password` | Change password |
| GET/POST | `/api/admin/players` | List / add players |
| PUT/DELETE | `/api/admin/players/<id>` | Update / deactivate player |
| GET/POST | `/api/admin/teams` | List / add teams |
| PUT | `/api/admin/teams/<id>` | Update team |
| POST | `/api/admin/seasons` | Create season |
| GET/POST/DELETE | `/api/admin/contracts` | Manage contracts |
| POST | `/api/admin/matches` | Add match |
| PUT | `/api/admin/matches/<id>` | Update match + summary |
| POST | `/api/admin/innings` | Add innings |
| POST | `/api/admin/batting-score` | Add batting score |
| POST | `/api/admin/bowling-score` | Add bowling score |
| GET/POST | `/api/admin/awards` | List / assign awards |
| DELETE | `/api/admin/awards/<id>` | Remove award |
| POST | `/api/admin/staff` | Add coaching staff |
| DELETE | `/api/admin/staff/<id>` | Deactivate staff |
| GET/POST | `/api/admin/owners` | List / add owners |
| GET/POST | `/api/admin/stadiums` | List / add stadiums |
| GET | `/api/admin/audit` | Audit log *(superadmin only)* |
| GET/POST | `/api/admin/users` | List / create admin users *(superadmin only)* |

---

## 🔒 Security Features

- Passwords hashed with **bcrypt** via `werkzeug.security` — no plain text storage
- Login **rate-limited** to 10 attempts per minute per IP
- Sessions expire after **8 hours** of inactivity
- All admin writes recorded in the **Audit_Log** table
- **CORS** restricted to `ALLOWED_ORIGIN` (configurable via `.env`)
- `.env` excluded from version control via `.gitignore`

---

## 🛠️ Tech Stack

```
Flask              — Python web framework
Flask-CORS         — Cross-Origin Resource Sharing
Flask-Limiter      — API rate limiting
mysql-connector-python — MySQL database driver
python-dotenv      — Environment variable management
werkzeug           — Password hashing (bcrypt)
```

---

## 👤 Author

**Pranav** — Database Management Systems / Full Stack Project  
GitHub: [Pranav310607](https://github.com/Pranav310607)
