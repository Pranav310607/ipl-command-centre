# IPL Command Centre

Open a final, drag across the run chart and see when the chase changed. Pick a batter or bowler to follow their season, then open any innings behind their figures.

![Season overview with the final, season leaders, run progression and league form](preview.png)

## Try the archive

1. [Download the project ZIP](https://github.com/Pranav310607/ipl-command-centre/archive/refs/heads/main.zip) and extract the whole folder.
2. Open **ipl_dashboard.html** in a modern browser. Keep the JavaScript, CSS and SVG files beside it.
3. Choose a season or press **/** to find a player, team or venue. Try **Kohli** in 2026 or compare **GT** and **RCB** across all seasons.

The archive works offline without installing any dependencies.

- **Overview** pairs the featured match with its run progression. Move over the graph, drag on a phone or use the arrow keys on the slider. Rings mark overs with wickets.
- **Matches** filters by team, stage, date or venue. Open the scorecard for batting, bowling, target and Super Over details.
- **Players** switches between runs and wickets. Select a player for a season log. Matches and Players can export the current filter to CSV.
- **Head to head** compares two franchises within a season or across the entire archive.

## How the scores are built

The snapshot contains 1,243 recorded matches from 2008 through 2026. The Python importer reads deliveries directly from the Cricsheet ZIP. It counts legal balls, calculates batting and bowling figures, stores end-of-over totals and uses registry IDs to group players. The browser computes leaderboards from the selected matches.

The MySQL scripts contain **24 demonstration fixtures across two seasons**, with sample scores and partial player records. Edits to those tables stay in the local database. They do not affect the historical archive.

- An innings of 18.4 overs contains 112 legal balls. Wides and no-balls do not count toward a bowler's legal deliveries. Wides do not count as balls faced. Byes and leg-byes are excluded from bowling runs.
- Super Overs appear in individual scorecards. Regulation totals and player leaderboards exclude them. A tiebreaker winner counts in head-to-head results.
- League form includes only recorded league games. Read the last five from left to right, newest on the right. Teams sort by wins, then fewer losses, then team code. Official standings can differ because some fixtures have no delivery data and net run rate is outside this calculation.
- Head-to-head comparisons combine historical names for Delhi, Punjab and RCB. Deccan Chargers and Sunrisers Hyderabad remain separate.

### Refresh the data

Download [IPL JSON from Cricsheet](https://cricsheet.org/downloads/ipl_json.zip). From the project directory, use Python 3.10 or later. The importer and scoring tests use only the standard library.

```sh
python build_archive.py path/to/ipl_json.zip
python -m unittest test_archive -v
```

This replaces `archive.js` and copies the supplied license to `DATA-LICENSE.txt`. To exercise the interface with Playwright, run the following in a development copy.

```sh
npm install --no-save --package-lock=false playwright
npx playwright install chromium
node test_ui.cjs
```

## Optional Flask and MySQL workspace

Use a fresh local MySQL 8 instance without an existing `IPL_DB` schema. Preserve any existing work before importing. In the MySQL client, working from the repository root, run

```sql
SOURCE ipldb.sql
SOURCE admin_setup.sql
```

Create a local database user with the required permissions on IPL_DB. Copy `.env.example` to `.env` and fill in your local connection details. Keep that file private. In a Python virtual environment, run

```sh
python -m pip install -r requirements.txt
python -m flask --app app create-admin your_username
python app.py
```

Enter a password of at least 12 characters at the prompt. If you upgraded an older copy, remove or change any old demo accounts in your own database. This version does not provision admin accounts over HTTP.

- [Archive](http://127.0.0.1:5000/) serves the same offline files through Flask.
- [Database tools](http://127.0.0.1:5000/database) opens the original database workspace, including admin actions and audit history.
- [Health check](http://127.0.0.1:5000/api/health) checks connectivity to the team table. A 503 indicates the database workspace is unavailable. The archive can still be opened.

The database workspace is intended for local development.

## Data credit

The match archive contains adapted data from [Cricsheet](https://cricsheet.org/), made available under the [Open Data Commons Attribution License 1.0](https://opendatacommons.org/licenses/by/1-0/). The [license supplied with the data](DATA-LICENSE.txt) is included. The score totals, graphs and rankings are calculated here. This independent project is unaffiliated with the IPL and its teams.
