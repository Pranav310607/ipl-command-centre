# IPL Command Centre

Open a final, drag across the run chart and see when the chase changed. Select a player to see their season and the matches behind their numbers.

![Season overview with the final, season leaders, run progression and league form](preview.png)

## Explore the archive

[Download the project ZIP](https://github.com/Pranav310607/ipl-command-centre/archive/refs/heads/main.zip), extract the whole folder and open **ipl_dashboard.html**. Keep the JavaScript, CSS and SVG files beside it. No server is needed for this view.

- Press **/** to find a player, team or venue. Try **Kohli** in 2026.
- Trace the score over by over using the pointer or arrow keys. A ring marks an over with at least one wicket.
- Open a scorecard for batting, bowling and Super Over details. Click a player to see their innings log.
- Filter matches and player rankings, export a CSV or compare two franchises across seasons.

## Inside the database

The browser archive and MySQL import use the same Cricsheet snapshot. It spans 2008–2026 and contains **1,243 matches, 2,480 regulation innings, 19,111 batting records and 14,700 bowling records**. The database includes 809 listed players, including squad members without an individual batting or bowling record. The browser ranks players with recorded performances.

The schema contains 16 cricket tables plus three optional administration tables. The tables for match rosters and Super Overs keep appearances and tiebreakers separate from regulation scorecards. Career totals and standings are SQL views, so changes show up without a separate refresh job. The database dashboard at `/database` reads the editable MySQL copy. Changes there leave the offline snapshot intact.

### Import into MySQL 8.4

Use a fresh local MySQL instance without an existing `IPL_DB` schema. The scripts do not migrate an older schema. Preserve your existing database and its edits. **Stop if a database creation error occurs.** Use a separate development instance when working with older copies.

From the project directory, open the MySQL client with an account that can create the schema, functions, procedures, views and triggers. Run the following in order. The middle script loads the historical records in one transaction.

```sql
SOURCE ipldb.sql
SOURCE records.sql
SOURCE admin_setup.sql
```

Use a separate local application account with SELECT, INSERT, UPDATE, DELETE and EXECUTE access on IPL_DB. Copy `.env.example` to `.env`, enter that account's connection details and keep the file private.

In a Python 3.10+ virtual environment, run

```sh
python -m pip install -r requirements.txt
python -m unittest test_database -v
python -m flask --app app create-admin your_username
python app.py
```

The CLI prompts for a password of at least 12 characters. There is no shared administrator password. The server defaults to 127.0.0.1 and is intended for local development. The login limit is per process. An admin change and its audit record share a transaction.

- [Database tools](http://127.0.0.1:5000/database) open squads, match results, standings, statistics and administration.
- [Health](http://127.0.0.1:5000/api/health) checks access to MySQL. The server responds with HTTP 503 when the database is unavailable.
- [2026 batting leaderboard](http://127.0.0.1:5000/api/seasons/19/top-batsmen?limit=10) returns the top ten as JSON.
- [2026 final](http://127.0.0.1:5000/api/matches/1535465/scorecard) returns its scorecard.

### Example queries

```sql
SELECT team_name, matches_played, wins, losses, no_results, points, nrr, nrr_matches
FROM v_points_table
WHERE season_no = 19
ORDER BY points DESC, nrr DESC;

SELECT p.name, c.matches_played, c.runs, c.batting_avg, c.strike_rate
FROM Career_Statistics c JOIN Player p USING (player_id)
ORDER BY c.runs DESC LIMIT 10;

CALL get_match_scorecard(1535465);
```

### Scoring conventions and limits

- Overs use cricket notation. **3.4 means 22 legal balls**. The SQL functions convert overs to balls before summing or dividing. Source-marked miscounted overs are retained.
- Batting average divides runs by dismissals. Strike rate is runs per 100 balls. A missing denominator returns NULL. Bowler wickets exclude run-outs. Byes and leg-byes do not count against the bowler.
- League points exclude scheduled matches and playoffs. A win gives two points and a no-result gives one per side. The champion comes from the final. Super Over figures stay out of career totals.
- Standings describe the recorded games. The NRR column uses completed, full-quota matches without revised targets or tiebreakers. All-out innings use the full quota. This calculation and missing abandoned games can produce differences from official tables. The offline form table sorts by wins, then fewer losses and team code.
- Delhi and Punjab retain their franchise identity across name changes. Deccan Chargers and Sunrisers Hyderabad remain separate. Match IDs come from the source. Season 1 is 2008.
- Contracts represent recorded squad membership. Salaries, biographical fields, staff and ownership are optional administrator data. They are deliberately left blank when unavailable. Awards in the seed identify outright statistical leaders. They are not a record of official ceremonies.

## Refresh and test

Download [IPL JSON from Cricsheet](https://cricsheet.org/downloads/ipl_json.zip). Run both importers against the same ZIP to regenerate the offline snapshot, database records and data license. Import the new SQL into a fresh instance before rerunning database tests. The read-only database tests compare the import with the unedited snapshot.

```sh
python build_archive.py path/to/ipl_json.zip
python build_records.py path/to/ipl_json.zip
python -m unittest test_archive -v
python -m unittest test_database -v
```

For browser regression tests, use Node.js and Playwright in a development copy.

```sh
npm install --no-save --package-lock=false playwright
npx playwright install chromium
node test_ui.cjs
```

## Data credit

The archive and SQL records contain adapted data from [Cricsheet](https://cricsheet.org/) under the [Open Data Commons Attribution License 1.0](https://opendatacommons.org/licenses/by/1-0/). The [original license](DATA-LICENSE.txt) is included. This project independently computes the scorecards, charts and rankings and is unaffiliated with the IPL or its teams.
