# IPL Command Centre — Flask REST API

A full-stack IPL analytics dashboard with a Flask backend, MySQL database, and a single-page HTML frontend.

---

## Quick Setup

### 1. Import the database

```bash
mysql -u root -p < ipldb.sql
mysql -u root -p IPL_DB < admin_setup.sql
```

### 2. Install Python dependencies

```bash
pip install -r requirements.txt
```

### 3. Configure environment

Copy `.env.example` to `.env` and fill in your credentials:

```bash
cp .env.example .env
```

Edit `.env`:
```
DB_HOST=localhost
DB_PORT=3306
DB_USER=root
DB_PASSWORD=your_password_here
DB_NAME=IPL_DB
FLASK_ENV=development
FLASK_DEBUG=0
```

> ⚠️ Never commit `.env` to version control — it's in `.gitignore`.

### 4. Start the server

```bash
python app.py
```

Server starts at **http://localhost:5000**

### 5. Initialize admin tables

Visit **http://localhost:5000/api/setup-admin** once in your browser.
This creates the Admin, Admin_Session, and Audit_Log tables and sets up the default admin user.

> Default login — username: `admin` / password: `admin123`
> **Change this immediately** after first login via the admin panel.

---

## Security notes

- Passwords are hashed with **bcrypt** (via `werkzeug.security`) — not plain SHA-256.
- Login is **rate-limited** to 10 attempts per minute per IP.
- Sessions expire after **8 hours** of inactivity.
- All admin writes are recorded in the **Audit_Log** table.
- Set `ALLOWED_ORIGIN` in `.env` to your frontend URL in production (default: `http://localhost:5000`).

---

## API Reference

### Health
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/health` | Server + DB connection check |

### Teams
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/teams` | All active teams |
| GET | `/api/teams/<id>` | Single team detail |
| GET | `/api/teams/<id>/squad?season=17` | Squad for a season |
| GET | `/api/teams/<id>/staff` | Coaching staff |
| GET | `/api/teams/<id>/stats?season=17` | Points table entry |

### Players
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/players` | All players — filter with `role`, `nationality`, `season`, `search` |
| GET | `/api/players/<id>` | Single player |
| GET | `/api/players/<id>/batting` | Career batting stats |
| GET | `/api/players/<id>/bowling` | Career bowling stats |
| GET | `/api/players/<id>/career` | Full career statistics |
| GET | `/api/players/<id>/matches` | Match history |
| GET | `/api/players/<id>/team?season=17` | Which team the player is in |
| POST | `/api/players/sync-stats/<id>` | Recalculate career stats |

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

### Stats
| Method | Route | Description |
|--------|-------|-------------|
| GET | `/api/stats/batting?season=17&limit=20` | Batting leaderboard |
| GET | `/api/stats/bowling?season=17&limit=20` | Bowling leaderboard |
| GET | `/api/stats/awards?season=17` | Awards |
| GET | `/api/stats/milestones?season=17` | 50s, 100s, 5-wicket hauls |
| GET | `/api/stats/head-to-head?team1=1&team2=2` | Head-to-head record |

### Admin (requires `X-Session-Id` header after login)
| Method | Route | Description |
|--------|-------|-------------|
| POST | `/api/admin/login` | Login (rate limited: 10/min) |
| POST | `/api/admin/logout` | Logout |
| GET | `/api/admin/me` | Current session info |
| POST | `/api/admin/change-password` | Change your password |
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
| POST | `/api/admin/staff` | Add staff |
| DELETE | `/api/admin/staff/<id>` | Deactivate staff |
| GET/POST | `/api/admin/owners` | List / add owners |
| GET/POST | `/api/admin/stadiums` | List / add stadiums |
| GET | `/api/admin/audit` | Audit log (superadmin only) |
| GET/POST | `/api/admin/users` | List / create admin users (superadmin only) |
