-- Use a fresh MySQL instance with no existing IPL_DB schema.
CREATE DATABASE IPL_DB
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE IPL_DB;

-- ============================================================
-- TABLES
-- ============================================================

CREATE TABLE Owner (
    owner_id    INT             PRIMARY KEY,
    name        VARCHAR(100)    NOT NULL,
    net_worth   DECIMAL(15,2),
    currency    VARCHAR(3)      DEFAULT 'USD',
    profession  VARCHAR(100),
    created_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    updated_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE Team (
    team_id     INT             PRIMARY KEY,
    name        VARCHAR(100)    NOT NULL UNIQUE,
    short_name  VARCHAR(5),
    slogan      VARCHAR(255),
    trophies    INT             DEFAULT 0 CHECK (trophies >= 0),
    sponsor     VARCHAR(100),
    home_ground VARCHAR(100),
    city        VARCHAR(100),
    logo_url    VARCHAR(255),
    is_active   BOOLEAN         DEFAULT 1,
    owner_id    INT,
    created_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    updated_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (owner_id) REFERENCES Owner(owner_id)
);

CREATE TABLE Player (
    player_id       INT             PRIMARY KEY,
    name            VARCHAR(100)    NOT NULL,
    age             INT             CHECK (age >= 16),
    role            VARCHAR(50)     CHECK (role IN ('Batsman','Bowler','All-rounder','Wicketkeeper')),
    jersey_no       INT             UNIQUE,
    debut_year      INT,
    nationality     VARCHAR(50),
    profile_image   VARCHAR(255),
    batting_style   VARCHAR(20)     CHECK (batting_style IN ('Right-hand','Left-hand')),
    bowling_style   VARCHAR(50),
    is_active       BOOLEAN         DEFAULT 1,
    created_at      TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP       DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE Season (
    season_no       INT             PRIMARY KEY,
    year            INT             NOT NULL,
    sponsor         VARCHAR(100),
    host_country    VARCHAR(50)     DEFAULT 'India',
    total_matches   INT,
    winner_team_id  INT,
    runner_up_id    INT,
    created_at      TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (winner_team_id) REFERENCES Team(team_id),
    FOREIGN KEY (runner_up_id)   REFERENCES Team(team_id)
);

CREATE TABLE Team_Captain (
    team_id     INT,
    player_id   INT,
    season_no   INT,
    PRIMARY KEY (team_id, season_no),
    FOREIGN KEY (team_id)   REFERENCES Team(team_id),
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);

CREATE TABLE Contract (
    team_id     INT,
    player_id   INT,
    season_no   INT,
    salary      DECIMAL(10,2) CHECK (salary > 0),
    PRIMARY KEY (team_id, player_id, season_no),
    FOREIGN KEY (team_id)   REFERENCES Team(team_id),
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);

CREATE TABLE Stadium (
    stadium_id  INT             PRIMARY KEY,
    name        VARCHAR(100)    NOT NULL,
    capacity    INT             CHECK (capacity > 0),
    location    VARCHAR(100),
    city        VARCHAR(100),
    area        VARCHAR(100),
    image_url   VARCHAR(255)
);

CREATE TABLE Staff (
    staff_id    INT             PRIMARY KEY,
    team_id     INT,
    name        VARCHAR(100)    NOT NULL,
    salary      DECIMAL(10,2),
    age         INT,
    nationality VARCHAR(50),
    position    VARCHAR(50)     CHECK (position IN (
                    'Head Coach','Assistant Coach','Bowling Coach',
                    'Batting Coach','Fielding Coach','Physio',
                    'Trainer','Manager','Analyst')),
    is_active   BOOLEAN         DEFAULT 1,
    created_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (team_id) REFERENCES Team(team_id)
);

CREATE TABLE Matches (
    match_id    INT             PRIMARY KEY,
    season_no   INT,
    match_no    INT,
    match_type  VARCHAR(20)     DEFAULT 'League'
                                CHECK (match_type IN (
                                    'League','Eliminator','Qualifier 1',
                                    'Qualifier 2','Final')),
    match_date  DATETIME,
    team1       INT,
    team2       INT,
    winner      INT,
    venue       INT,
    created_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    CHECK (team1 <> team2),
    FOREIGN KEY (season_no) REFERENCES Season(season_no),
    FOREIGN KEY (team1)     REFERENCES Team(team_id),
    FOREIGN KEY (team2)     REFERENCES Team(team_id),
    FOREIGN KEY (winner)    REFERENCES Team(team_id),
    FOREIGN KEY (venue)     REFERENCES Stadium(stadium_id)
);

CREATE TABLE Match_Summary (
    match_id        INT,
    season_no       INT,
    toss_winner     INT,
    decision        VARCHAR(20) CHECK (decision IN ('Bat','Field')),
    win_by_runs     INT         DEFAULT NULL,
    win_by_wickets  INT         DEFAULT NULL,
    player_of_match INT         DEFAULT NULL,
    PRIMARY KEY (match_id, season_no),
    FOREIGN KEY (match_id)        REFERENCES Matches(match_id),
    FOREIGN KEY (season_no)       REFERENCES Season(season_no),
    FOREIGN KEY (toss_winner)     REFERENCES Team(team_id),
    FOREIGN KEY (player_of_match) REFERENCES Player(player_id)
);

CREATE TABLE Innings (
    innings_id      INT             PRIMARY KEY,
    match_id        INT,
    season_no       INT,
    innings_no      INT             CHECK (innings_no IN (1, 2)),
    batting_team    INT,
    runs            INT             DEFAULT 0,
    wickets         INT             DEFAULT 0,
    overs           DECIMAL(4,1)    CHECK (overs >= 0 AND overs <= 20.0),
    extras          INT             DEFAULT 0,
    UNIQUE (match_id, innings_no),
    FOREIGN KEY (match_id)     REFERENCES Matches(match_id),
    FOREIGN KEY (season_no)    REFERENCES Season(season_no),
    FOREIGN KEY (batting_team) REFERENCES Team(team_id)
);

CREATE TABLE Batting_Score (
    innings_id  INT,
    player_id   INT,
    runs        INT     DEFAULT 0,
    balls       INT     DEFAULT 0,
    fours       INT     DEFAULT 0,
    sixes       INT     DEFAULT 0,
    is_out      BOOLEAN DEFAULT 0,
    dismissal   VARCHAR(50),
    PRIMARY KEY (innings_id, player_id),
    FOREIGN KEY (innings_id) REFERENCES Innings(innings_id),
    FOREIGN KEY (player_id)  REFERENCES Player(player_id)
);

CREATE TABLE Bowling_Score (
    innings_id      INT,
    player_id       INT,
    overs           DECIMAL(4,1),
    maidens         INT     DEFAULT 0,
    wickets         INT     DEFAULT 0,
    runs_conceded   INT     DEFAULT 0,
    wides           INT     DEFAULT 0,
    no_balls        INT     DEFAULT 0,
    PRIMARY KEY (innings_id, player_id),
    FOREIGN KEY (innings_id) REFERENCES Innings(innings_id),
    FOREIGN KEY (player_id)  REFERENCES Player(player_id)
);

CREATE TABLE Awards (
    award_id    INT             PRIMARY KEY,
    award_name  VARCHAR(100)    NOT NULL,
    player_id   INT,
    season_no   INT,
    UNIQUE (award_name, season_no),
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);

CREATE TABLE Points_Table (
    team_id         INT,
    season_no       INT,
    matches_played  INT          DEFAULT 0,
    wins            INT          DEFAULT 0,
    losses          INT          DEFAULT 0,
    no_results      INT          DEFAULT 0,
    points          INT          DEFAULT 0,
    nrr             DECIMAL(5,2) DEFAULT 0.00,
    PRIMARY KEY (team_id, season_no),
    FOREIGN KEY (team_id)   REFERENCES Team(team_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);

CREATE TABLE Career_Statistics (
    player_id       INT          PRIMARY KEY,
    matches_played  INT          DEFAULT 0,
    runs            INT          DEFAULT 0,
    balls_faced     INT          DEFAULT 0,
    highest_score   INT          DEFAULT 0,
    batting_avg     DECIMAL(6,2) DEFAULT 0.00,
    strike_rate     DECIMAL(6,2) DEFAULT 0.00,
    fifties         INT          DEFAULT 0,
    hundreds        INT          DEFAULT 0,
    fours           INT          DEFAULT 0,
    sixes           INT          DEFAULT 0,
    wickets         INT          DEFAULT 0,
    overs_bowled    DECIMAL(6,1) DEFAULT 0.0,
    best_figures    VARCHAR(10),
    bowling_avg     DECIMAL(6,2) DEFAULT 0.00,
    economy         DECIMAL(5,2) DEFAULT 0.00,
    FOREIGN KEY (player_id) REFERENCES Player(player_id)
);

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_matches_season_date ON Matches(season_no, match_date);
CREATE INDEX idx_matches_winner      ON Matches(winner);
CREATE INDEX idx_contract_season     ON Contract(season_no);
CREATE INDEX idx_contract_player     ON Contract(player_id);
CREATE INDEX idx_batting_innings     ON Batting_Score(innings_id);
CREATE INDEX idx_bowling_innings     ON Bowling_Score(innings_id);
CREATE INDEX idx_innings_match       ON Innings(match_id);
CREATE INDEX idx_player_active       ON Player(is_active);
CREATE INDEX idx_team_active         ON Team(is_active);
CREATE INDEX idx_points_season       ON Points_Table(season_no, points DESC);

-- ============================================================
-- TRIGGERS
-- ============================================================
DELIMITER $$

DROP TRIGGER IF EXISTS validate_match_winner$$
CREATE TRIGGER validate_match_winner
BEFORE INSERT ON Matches
FOR EACH ROW
BEGIN
    IF NEW.winner IS NOT NULL AND NEW.winner NOT IN (NEW.team1, NEW.team2) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Winner must be one of the two playing teams.';
    END IF;
END$$

DROP TRIGGER IF EXISTS validate_match_winner_update$$
CREATE TRIGGER validate_match_winner_update
BEFORE UPDATE ON Matches
FOR EACH ROW
BEGIN
    IF NEW.winner IS NOT NULL AND NEW.winner NOT IN (NEW.team1, NEW.team2) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Winner must be one of the two playing teams.';
    END IF;
END$$

DROP TRIGGER IF EXISTS init_points_on_contract$$
CREATE TRIGGER init_points_on_contract
AFTER INSERT ON Contract
FOR EACH ROW
BEGIN
    INSERT IGNORE INTO Points_Table
        (team_id, season_no, matches_played, wins, losses, no_results, points, nrr)
    VALUES
        (NEW.team_id, NEW.season_no, 0, 0, 0, 0, 0, 0.00);
END$$

DROP TRIGGER IF EXISTS update_points_after_match$$
CREATE TRIGGER update_points_after_match
AFTER INSERT ON Matches
FOR EACH ROW
BEGIN
    DECLARE loser INT;
    IF NEW.winner IS NOT NULL THEN
        SET loser = CASE WHEN NEW.winner = NEW.team1 THEN NEW.team2 ELSE NEW.team1 END;
        INSERT INTO Points_Table (team_id, season_no, matches_played, wins, losses, points)
        VALUES (NEW.winner, NEW.season_no, 1, 1, 0, 2)
        ON DUPLICATE KEY UPDATE
            wins           = wins + 1,
            matches_played = matches_played + 1,
            points         = points + 2;
        INSERT INTO Points_Table (team_id, season_no, matches_played, wins, losses, points)
        VALUES (loser, NEW.season_no, 1, 0, 1, 0)
        ON DUPLICATE KEY UPDATE
            losses         = losses + 1,
            matches_played = matches_played + 1;
    ELSE
        INSERT INTO Points_Table (team_id, season_no, matches_played, no_results, points)
        VALUES (NEW.team1, NEW.season_no, 1, 1, 1)
        ON DUPLICATE KEY UPDATE
            no_results     = no_results + 1,
            matches_played = matches_played + 1,
            points         = points + 1;
        INSERT INTO Points_Table (team_id, season_no, matches_played, no_results, points)
        VALUES (NEW.team2, NEW.season_no, 1, 1, 1)
        ON DUPLICATE KEY UPDATE
            no_results     = no_results + 1,
            matches_played = matches_played + 1,
            points         = points + 1;
    END IF;
END$$

DROP TRIGGER IF EXISTS init_career_stats$$
CREATE TRIGGER init_career_stats
AFTER INSERT ON Player
FOR EACH ROW
BEGIN
    INSERT IGNORE INTO Career_Statistics (player_id) VALUES (NEW.player_id);
END$$

DROP TRIGGER IF EXISTS check_runs$$
CREATE TRIGGER check_runs
BEFORE INSERT ON Batting_Score
FOR EACH ROW
BEGIN
    IF NEW.runs < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Runs cannot be negative';
    END IF;
END$$

DELIMITER ;

-- ============================================================
-- FUNCTIONS
-- ============================================================
DELIMITER $$

DROP FUNCTION IF EXISTS calc_strike_rate$$
CREATE FUNCTION calc_strike_rate(runs INT, balls INT)
RETURNS DECIMAL(6,2)
DETERMINISTIC
BEGIN
    IF balls = 0 THEN RETURN 0.00; END IF;
    RETURN ROUND((runs * 100.0) / balls, 2);
END$$

DROP FUNCTION IF EXISTS calc_bowling_avg$$
CREATE FUNCTION calc_bowling_avg(runs INT, wickets INT)
RETURNS DECIMAL(6,2)
DETERMINISTIC
BEGIN
    IF wickets = 0 THEN RETURN 0.00; END IF;
    RETURN ROUND(runs / wickets, 2);
END$$

DROP FUNCTION IF EXISTS calc_economy$$
CREATE FUNCTION calc_economy(runs INT, overs DECIMAL(4,1))
RETURNS DECIMAL(5,2)
DETERMINISTIC
BEGIN
    IF overs = 0 THEN RETURN 0.00; END IF;
    RETURN ROUND(runs / overs, 2);
END$$

DROP FUNCTION IF EXISTS calc_nrr$$
CREATE FUNCTION calc_nrr(p_team_id INT, p_season_no INT)
RETURNS DECIMAL(5,2)
DETERMINISTIC
BEGIN
    DECLARE v_runs_scored   DECIMAL(10,1) DEFAULT 0;
    DECLARE v_overs_faced   DECIMAL(10,1) DEFAULT 0;
    DECLARE v_runs_conceded DECIMAL(10,1) DEFAULT 0;
    DECLARE v_overs_bowled  DECIMAL(10,1) DEFAULT 0;

    SELECT COALESCE(SUM(i.runs), 0), COALESCE(SUM(i.overs), 0)
    INTO   v_runs_scored, v_overs_faced
    FROM   Innings i
    WHERE  i.batting_team = p_team_id
      AND  i.season_no    = p_season_no;

    SELECT COALESCE(SUM(i.runs), 0), COALESCE(SUM(i.overs), 0)
    INTO   v_runs_conceded, v_overs_bowled
    FROM   Innings i
    JOIN   Matches m ON m.match_id = i.match_id
    WHERE  i.batting_team <> p_team_id
      AND  i.season_no    = p_season_no
      AND  (m.team1 = p_team_id OR m.team2 = p_team_id);

    IF v_overs_faced = 0 OR v_overs_bowled = 0 THEN
        RETURN 0.00;
    END IF;

    RETURN ROUND(
        (v_runs_scored / v_overs_faced) - (v_runs_conceded / v_overs_bowled),
    2);
END$$

DELIMITER ;

-- ============================================================
-- STORED PROCEDURES
-- ============================================================
DELIMITER $$

DROP PROCEDURE IF EXISTS add_player$$
CREATE PROCEDURE add_player(
    IN p_id INT, IN p_name VARCHAR(100), IN p_age INT,
    IN p_role VARCHAR(50), IN p_jersey INT, IN p_debut INT,
    IN p_nationality VARCHAR(50), IN p_batting VARCHAR(20),
    IN p_bowling VARCHAR(50), IN p_image VARCHAR(255)
)
BEGIN
    INSERT INTO Player
        (player_id, name, age, role, jersey_no, debut_year,
         nationality, batting_style, bowling_style, profile_image)
    VALUES
        (p_id, p_name, p_age, p_role, p_jersey, p_debut,
         p_nationality, p_batting, p_bowling, p_image);
END$$

DROP PROCEDURE IF EXISTS GetTeamPlayers$$
CREATE PROCEDURE GetTeamPlayers(IN t_id INT)
BEGIN
    DECLARE done  INT DEFAULT 0;
    DECLARE pname VARCHAR(100);
    DECLARE cur CURSOR FOR
        SELECT p.name FROM Player p
        JOIN Contract c ON c.player_id = p.player_id
        WHERE c.team_id = t_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;
    OPEN cur;
    read_loop: LOOP
        FETCH cur INTO pname;
        IF done THEN LEAVE read_loop; END IF;
        SELECT pname AS player_name;
    END LOOP;
    CLOSE cur;
END$$

DROP PROCEDURE IF EXISTS update_nrr$$
CREATE PROCEDURE update_nrr(IN p_season_no INT)
BEGIN
    DECLARE done    INT DEFAULT 0;
    DECLARE v_team  INT;
    DECLARE cur CURSOR FOR
        SELECT DISTINCT team_id FROM Points_Table WHERE season_no = p_season_no;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;

    OPEN cur;
    nrr_loop: LOOP
        FETCH cur INTO v_team;
        IF done THEN LEAVE nrr_loop; END IF;
        UPDATE Points_Table
        SET    nrr = calc_nrr(v_team, p_season_no)
        WHERE  team_id   = v_team
          AND  season_no = p_season_no;
    END LOOP;
    CLOSE cur;

    SELECT CONCAT('NRR updated for all teams in season ', p_season_no) AS result;
END$$

DROP PROCEDURE IF EXISTS finalize_season_winner$$
CREATE PROCEDURE finalize_season_winner(IN p_season_no INT)
BEGIN
    DECLARE top_team  INT;
    DECLARE runner_up INT;

    CALL update_nrr(p_season_no);

    SELECT team_id INTO top_team
    FROM Points_Table WHERE season_no = p_season_no
    ORDER BY points DESC, nrr DESC LIMIT 1;

    SELECT team_id INTO runner_up
    FROM Points_Table WHERE season_no = p_season_no
      AND team_id <> top_team
    ORDER BY points DESC, nrr DESC LIMIT 1;

    UPDATE Season
    SET winner_team_id = top_team,
        runner_up_id   = runner_up
    WHERE season_no = p_season_no;

    SELECT CONCAT('Season ', p_season_no,
                  ' finalized. Winner team_id: ', top_team,
                  ', Runner-up team_id: ', runner_up) AS result;
END$$

DROP PROCEDURE IF EXISTS update_career_stats$$
CREATE PROCEDURE update_career_stats(IN p_player_id INT)
BEGIN
    DECLARE v_matches  INT DEFAULT 0;
    DECLARE v_runs     INT DEFAULT 0;
    DECLARE v_balls    INT DEFAULT 0;
    DECLARE v_highest  INT DEFAULT 0;
    DECLARE v_fifties  INT DEFAULT 0;
    DECLARE v_hundreds INT DEFAULT 0;
    DECLARE v_fours    INT DEFAULT 0;
    DECLARE v_sixes    INT DEFAULT 0;
    DECLARE v_wickets  INT DEFAULT 0;
    DECLARE v_overs    DECIMAL(6,1) DEFAULT 0.0;
    DECLARE v_runs_con INT DEFAULT 0;
    DECLARE v_best_w   INT DEFAULT 0;
    DECLARE v_best_r   INT DEFAULT 0;

    SELECT COUNT(DISTINCT i.match_id),
           COALESCE(SUM(bs.runs),0), COALESCE(SUM(bs.balls),0),
           COALESCE(MAX(bs.runs),0),
           COALESCE(SUM(CASE WHEN bs.runs>=50 AND bs.runs<100 THEN 1 ELSE 0 END),0),
           COALESCE(SUM(CASE WHEN bs.runs>=100 THEN 1 ELSE 0 END),0),
           COALESCE(SUM(bs.fours),0), COALESCE(SUM(bs.sixes),0)
    INTO v_matches, v_runs, v_balls, v_highest,
         v_fifties, v_hundreds, v_fours, v_sixes
    FROM Batting_Score bs
    JOIN Innings i ON i.innings_id = bs.innings_id
    WHERE bs.player_id = p_player_id;

    SELECT COALESCE(SUM(bw.wickets),0),
           COALESCE(SUM(bw.overs),0.0),
           COALESCE(SUM(bw.runs_conceded),0)
    INTO v_wickets, v_overs, v_runs_con
    FROM Bowling_Score bw WHERE bw.player_id = p_player_id;

    SELECT wickets, runs_conceded INTO v_best_w, v_best_r
    FROM Bowling_Score WHERE player_id = p_player_id
    ORDER BY wickets DESC, runs_conceded ASC LIMIT 1;

    INSERT INTO Career_Statistics
        (player_id, matches_played, runs, balls_faced, highest_score,
         batting_avg, strike_rate, fifties, hundreds, fours, sixes,
         wickets, overs_bowled, best_figures, bowling_avg, economy)
    VALUES (p_player_id, v_matches, v_runs, v_balls, v_highest,
        calc_strike_rate(v_runs, v_balls), calc_strike_rate(v_runs, v_balls),
        v_fifties, v_hundreds, v_fours, v_sixes, v_wickets, v_overs,
        CONCAT(v_best_w,'/',v_best_r),
        calc_bowling_avg(v_runs_con, v_wickets),
        calc_economy(v_runs_con, v_overs))
    ON DUPLICATE KEY UPDATE
        matches_played = v_matches, runs = v_runs, balls_faced = v_balls,
        highest_score  = v_highest,
        batting_avg    = calc_strike_rate(v_runs, v_balls),
        strike_rate    = calc_strike_rate(v_runs, v_balls),
        fifties=v_fifties, hundreds=v_hundreds, fours=v_fours, sixes=v_sixes,
        wickets=v_wickets, overs_bowled=v_overs,
        best_figures   = CONCAT(v_best_w,'/',v_best_r),
        bowling_avg    = calc_bowling_avg(v_runs_con, v_wickets),
        economy        = calc_economy(v_runs_con, v_overs);
END$$

DROP PROCEDURE IF EXISTS get_match_scorecard$$
CREATE PROCEDURE get_match_scorecard(IN p_match_id INT)
BEGIN
    SELECT m.match_id, m.match_date, m.match_type, s.year AS season_year,
        t1.name AS team1_name, t2.name AS team2_name, tw.name AS winner_name,
        ms.decision AS toss_decision, tt.name AS toss_winner_name,
        ms.win_by_runs, ms.win_by_wickets,
        p.name AS player_of_match, st.name AS venue_name, st.city AS venue_city
    FROM Matches m
    JOIN Season      s   ON s.season_no   = m.season_no
    JOIN Team        t1  ON t1.team_id    = m.team1
    JOIN Team        t2  ON t2.team_id    = m.team2
    LEFT JOIN Team   tw  ON tw.team_id    = m.winner
    LEFT JOIN Match_Summary ms ON ms.match_id = m.match_id
    LEFT JOIN Team   tt  ON tt.team_id    = ms.toss_winner
    LEFT JOIN Player p   ON p.player_id   = ms.player_of_match
    JOIN Stadium     st  ON st.stadium_id = m.venue
    WHERE m.match_id = p_match_id;

    SELECT inn.innings_no, pl.name AS batsman,
        bs.runs, bs.balls, bs.fours, bs.sixes,
        calc_strike_rate(bs.runs, bs.balls) AS strike_rate, bs.dismissal
    FROM Batting_Score bs
    JOIN Innings inn ON inn.innings_id = bs.innings_id
    JOIN Player  pl  ON pl.player_id   = bs.player_id
    WHERE inn.match_id = p_match_id
    ORDER BY inn.innings_no, bs.runs DESC;

    SELECT inn.innings_no, pl.name AS bowler,
        bw.overs, bw.maidens, bw.wickets, bw.runs_conceded,
        calc_economy(bw.runs_conceded, bw.overs) AS economy
    FROM Bowling_Score bw
    JOIN Innings inn ON inn.innings_id = bw.innings_id
    JOIN Player  pl  ON pl.player_id   = bw.player_id
    WHERE inn.match_id = p_match_id
    ORDER BY inn.innings_no, bw.wickets DESC;
END$$

DELIMITER ;

-- ============================================================
-- VIEWS
-- ============================================================

CREATE VIEW v_points_table AS
SELECT t.team_id, t.name AS team_name, t.short_name, t.logo_url,
    pt.season_no, pt.matches_played, pt.wins, pt.losses,
    pt.no_results, pt.points, pt.nrr
FROM Points_Table pt
JOIN Team t ON t.team_id = pt.team_id
ORDER BY pt.season_no, pt.points DESC, pt.nrr DESC;

CREATE VIEW v_batting_stats AS
SELECT p.player_id, p.name, p.nationality, p.profile_image,
    t.team_id,
    t.name       AS team_name,
    t.short_name AS team_short_name,
    t.logo_url   AS team_logo,
    i.season_no,
    COUNT(DISTINCT i.match_id)                    AS matches,
    COALESCE(SUM(bs.runs),0)                      AS total_runs,
    COALESCE(MAX(bs.runs),0)                      AS highest_score,
    COALESCE(SUM(bs.fours),0)                     AS fours,
    COALESCE(SUM(bs.sixes),0)                     AS sixes,
    ROUND(COALESCE(SUM(bs.runs),0)/NULLIF(COUNT(bs.player_id),0),2) AS batting_avg,
    calc_strike_rate(COALESCE(SUM(bs.runs),0),COALESCE(SUM(bs.balls),0)) AS strike_rate
FROM Player p
LEFT JOIN Batting_Score bs ON bs.player_id = p.player_id
LEFT JOIN Innings       i  ON i.innings_id = bs.innings_id
LEFT JOIN Contract      c  ON c.player_id  = p.player_id AND c.season_no = i.season_no
LEFT JOIN Team          t  ON t.team_id    = c.team_id
WHERE p.is_active = 1
GROUP BY p.player_id, p.name, p.nationality, p.profile_image,
         t.team_id, t.name, t.short_name, t.logo_url, i.season_no;

CREATE VIEW v_bowling_stats AS
SELECT p.player_id, p.name, p.nationality, p.profile_image,
    t.team_id,
    t.name       AS team_name,
    t.short_name AS team_short_name,
    t.logo_url   AS team_logo,
    i.season_no,
    COUNT(DISTINCT i.match_id)                         AS matches,
    COALESCE(SUM(bw.wickets),0)                        AS total_wickets,
    COALESCE(SUM(bw.overs),0.0)                        AS total_overs,
    COALESCE(SUM(bw.runs_conceded),0)                  AS runs_conceded,
    calc_bowling_avg(COALESCE(SUM(bw.runs_conceded),0),COALESCE(SUM(bw.wickets),0)) AS bowling_avg,
    calc_economy(COALESCE(SUM(bw.runs_conceded),0),COALESCE(SUM(bw.overs),0.0))     AS economy
FROM Player p
LEFT JOIN Bowling_Score bw ON bw.player_id = p.player_id
LEFT JOIN Innings       i  ON i.innings_id = bw.innings_id
LEFT JOIN Contract      c  ON c.player_id  = p.player_id AND c.season_no = i.season_no
LEFT JOIN Team          t  ON t.team_id    = c.team_id
WHERE p.is_active = 1
GROUP BY p.player_id, p.name, p.nationality, p.profile_image,
         t.team_id, t.name, t.short_name, t.logo_url, i.season_no;

CREATE VIEW v_match_schedule AS
SELECT m.match_id, m.season_no, s.year AS season_year,
    m.match_no, m.match_type, m.match_date,
    t1.name AS team1_name, t1.short_name AS team1_short, t1.logo_url AS team1_logo,
    t2.name AS team2_name, t2.short_name AS team2_short, t2.logo_url AS team2_logo,
    tw.name AS winner_name, tw.short_name AS winner_short,
    st.name AS venue_name, st.city AS venue_city
FROM Matches m
JOIN Season      s   ON s.season_no   = m.season_no
JOIN Team        t1  ON t1.team_id    = m.team1
JOIN Team        t2  ON t2.team_id    = m.team2
LEFT JOIN Team   tw  ON tw.team_id    = m.winner
JOIN Stadium     st  ON st.stadium_id = m.venue
ORDER BY m.match_date;

CREATE VIEW v_team_squad AS
SELECT t.team_id, t.name AS team_name, t.short_name, t.logo_url,
    c.season_no, p.player_id, p.name AS player_name, p.role,
    p.jersey_no, p.nationality, p.profile_image, c.salary,
    CASE WHEN tc.player_id IS NOT NULL THEN 1 ELSE 0 END AS is_captain
FROM Contract c
JOIN Team   t  ON t.team_id   = c.team_id
JOIN Player p  ON p.player_id = c.player_id
LEFT JOIN Team_Captain tc ON tc.team_id   = c.team_id
                          AND tc.player_id = c.player_id
                          AND tc.season_no = c.season_no
WHERE p.is_active = 1
ORDER BY t.name, c.season_no, p.role;

CREATE VIEW v_season_awards AS
SELECT a.season_no, s.year AS season_year, a.award_name,
    p.player_id, p.name AS player_name, p.nationality, p.profile_image,
    t.name AS team_name
FROM Awards a
JOIN Season   s  ON s.season_no = a.season_no
JOIN Player   p  ON p.player_id = a.player_id
JOIN Contract c  ON c.player_id = a.player_id AND c.season_no = a.season_no
JOIN Team     t  ON t.team_id   = c.team_id
ORDER BY a.season_no, a.award_name;

CREATE VIEW v_batting_milestones AS
SELECT
    p.player_id,
    p.name                                                    AS player_name,
    p.nationality,
    p.profile_image,
    t.team_id,
    t.name                                                    AS team_name,
    t.short_name                                              AS team_short_name,
    t.logo_url                                                AS team_logo,
    i.season_no,
    COALESCE(SUM(CASE WHEN bs.runs >= 50 AND bs.runs < 100 THEN 1 ELSE 0 END), 0) AS fifties,
    COALESCE(SUM(CASE WHEN bs.runs >= 100                  THEN 1 ELSE 0 END), 0) AS hundreds,
    -- TOTAL = (50s × 10) + (100s × 20) — classic milestone point weighting
    (COALESCE(SUM(CASE WHEN bs.runs >= 50 AND bs.runs < 100 THEN 1 ELSE 0 END), 0) * 10)
    + (COALESCE(SUM(CASE WHEN bs.runs >= 100 THEN 1 ELSE 0 END), 0) * 20)        AS milestone_points
FROM Player p
LEFT JOIN Batting_Score bs ON bs.player_id = p.player_id
LEFT JOIN Innings       i  ON i.innings_id  = bs.innings_id
LEFT JOIN Contract      c  ON c.player_id   = p.player_id AND c.season_no = i.season_no
LEFT JOIN Team          t  ON t.team_id     = c.team_id
WHERE p.is_active = 1
GROUP BY
    p.player_id, p.name, p.nationality, p.profile_image,
    t.team_id, t.name, t.short_name, t.logo_url, i.season_no
ORDER BY milestone_points DESC, hundreds DESC, fifties DESC;

-- ============================================================
-- DATA: Owners
-- ============================================================
INSERT INTO Owner (owner_id, name, net_worth, currency, profession) VALUES
(1,  'N. Srinivasan',  3500.00,  'USD', 'Businessman'),
(2,  'Mukesh Ambani',  92000.00, 'USD', 'Industrialist'),
(3,  'Vijay Mallya',   700.00,   'USD', 'Businessman'),
(4,  'Shah Rukh Khan', 770.00,   'USD', 'Actor'),
(5,  'GMR Group',      2000.00,  'USD', 'Conglomerate'),
(6,  'Preity Zinta',   55.00,    'USD', 'Actress'),
(7,  'Lancer Capital', 400.00,   'USD', 'Investment Firm'),
(8,  'Capri Global',   300.00,   'USD', 'Finance'),
(9,  'Glazer Family',  4500.00,  'USD', 'Businessman'),
(10, 'Sanjiv Goenka',  2500.00,  'USD', 'Industrialist');

-- ============================================================
-- DATA: Teams
-- ============================================================
INSERT INTO Team (team_id, name, short_name, slogan, trophies, home_ground, city, owner_id) VALUES
(1,  'Chennai Super Kings',         'CSK',  'Whistle Podu',        5, 'MA Chidambaram Stadium',  'Chennai',   1),
(2,  'Mumbai Indians',              'MI',   'Duniya Hila Denge',   5, 'Wankhede Stadium',         'Mumbai',    2),
(3,  'Royal Challengers Bengaluru', 'RCB',  'Ee Sala Cup Namde',   0, 'M. Chinnaswamy Stadium',  'Bengaluru', 3),
(4,  'Kolkata Knight Riders',       'KKR',  'Korbo Lorbo Jeetbo',  3, 'Eden Gardens',             'Kolkata',   4),
(5,  'Delhi Capitals',              'DC',   'Roar Macha',          0, 'Arun Jaitley Stadium',     'Delhi',     5),
(6,  'Punjab Kings',                'PBKS', 'Sher Punjab Da Roar', 0, 'PCA Stadium',              'Mohali',    6),
(7,  'Rajasthan Royals',            'RR',   'Halla Bol',           2, 'Sawai Mansingh Stadium',   'Jaipur',    7),
(8,  'Sunrisers Hyderabad',         'SRH',  'Orange Army',         1, 'Rajiv Gandhi Stadium',     'Hyderabad', 8),
(9,  'Lucknow Super Giants',        'LSG',  'Ab Apna Time Aayega', 0, 'BRSABV Ekana Stadium',     'Lucknow',   9),
(10, 'Gujarat Titans',              'GT',   'Aava De',             2, 'Narendra Modi Stadium',    'Ahmedabad', 10);

-- ============================================================
-- DATA: Stadiums
-- ============================================================
INSERT INTO Stadium (stadium_id, name, capacity, location, city) VALUES
(1, 'MA Chidambaram Stadium',  50000,  'Chepauk',         'Chennai'),
(2, 'Wankhede Stadium',        33000,  'Marine Lines',    'Mumbai'),
(3, 'M. Chinnaswamy Stadium',  40000,  'Cubbon Park',     'Bengaluru'),
(4, 'Eden Gardens',            66000,  'BBD Bagh',        'Kolkata'),
(5, 'Narendra Modi Stadium',  132000,  'Motera',          'Ahmedabad'),
(6, 'Rajiv Gandhi Stadium',    55000,  'Uppal',           'Hyderabad'),
(7, 'Sawai Mansingh Stadium',  30000,  'SMS',             'Jaipur'),
(8, 'Arun Jaitley Stadium',    41820,  'Feroz Shah Kotla','Delhi');

-- ============================================================
-- DATA: Seasons
-- ============================================================
INSERT INTO Season (season_no, year, sponsor, total_matches) VALUES
(17, 2024, 'TATA', 74),
(18, 2025, 'TATA', 74);

-- ============================================================
-- DATA: Players (80 players – all jersey_no unique)
-- Fixed conflicts:
--   Player 27 Andre Russell      : 12  → 112
--   Player 53 Trent Boult RR     : 71  → 171
--   Player 56 Yuzvendra Chahal RR: 44  → 144
--   Player 74 Hardik Pandya GT   : 101 → 201
--   Player 75 Rashid Khan GT     : 87  → 187
--   Player 77 Mohammed Shami     : 102 → 202
--   Player 78 Wriddhiman Saha    : 103 → 203
--   Player 80 Vijay Shankar      : 104 → 204
-- ============================================================
INSERT INTO Player (player_id, name, age, role, jersey_no, debut_year, nationality, batting_style, bowling_style) VALUES
-- CSK (1-8)
(1,  'MS Dhoni',            42, 'Wicketkeeper', 7,   2004, 'Indian',        'Right-hand', NULL),
(2,  'Ruturaj Gaikwad',     27, 'Batsman',      31,  2019, 'Indian',        'Right-hand', NULL),
(3,  'Ravindra Jadeja',     35, 'All-rounder',  8,   2008, 'Indian',        'Left-hand',  'Left-arm spin'),
(4,  'Deepak Chahar',       31, 'Bowler',       90,  2018, 'Indian',        'Right-hand', 'Right-arm medium'),
(5,  'Shivam Dube',         30, 'All-rounder',  57,  2019, 'Indian',        'Left-hand',  'Right-arm medium'),
(6,  'Ajinkya Rahane',      35, 'Batsman',      27,  2008, 'Indian',        'Right-hand', NULL),
(7,  'Tushar Deshpande',    27, 'Bowler',       62,  2022, 'Indian',        'Right-hand', 'Right-arm fast'),
(8,  'Matheesha Pathirana', 21, 'Bowler',       49,  2022, 'Sri Lankan',    'Right-hand', 'Right-arm fast'),
-- MI (9-16)
(9,  'Rohit Sharma',        36, 'Batsman',      45,  2007, 'Indian',        'Right-hand', NULL),
(10, 'Jasprit Bumrah',      30, 'Bowler',       93,  2013, 'Indian',        'Right-hand', 'Right-arm fast'),
(11, 'Hardik Pandya',       30, 'All-rounder',  228, 2015, 'Indian',        'Right-hand', 'Right-arm medium'),
(12, 'Ishan Kishan',        25, 'Wicketkeeper', 50,  2018, 'Indian',        'Left-hand',  NULL),
(13, 'Tilak Varma',         21, 'Batsman',      12,  2022, 'Indian',        'Left-hand',  NULL),
(14, 'Suryakumar Yadav',    33, 'Batsman',      73,  2018, 'Indian',        'Right-hand', NULL),
(15, 'Trent Boult',         35, 'Bowler',       29,  2011, 'New Zealander', 'Right-hand', 'Left-arm fast'),
(16, 'Romario Shepherd',    28, 'All-rounder',  15,  2021, 'West Indian',   'Right-hand', 'Right-arm fast'),
-- RCB (17-24)
(17, 'Virat Kohli',         35, 'Batsman',      18,  2008, 'Indian',        'Right-hand', NULL),
(18, 'Faf du Plessis',      39, 'Batsman',      13,  2009, 'South African', 'Right-hand', NULL),
(19, 'Glenn Maxwell',       35, 'All-rounder',  32,  2013, 'Australian',    'Right-hand', 'Off spin'),
(20, 'Mohammed Siraj',      30, 'Bowler',       76,  2018, 'Indian',        'Right-hand', 'Right-arm fast'),
(21, 'Dinesh Karthik',      39, 'Wicketkeeper', 59,  2005, 'Indian',        'Right-hand', NULL),
(22, 'Yuzvendra Chahal',    33, 'Bowler',       3,   2014, 'Indian',        'Right-hand', 'Leg spin'),
(23, 'Anuj Rawat',          24, 'Wicketkeeper', 51,  2022, 'Indian',        'Left-hand',  NULL),
(24, 'Reece Topley',        30, 'Bowler',       33,  2021, 'English',       'Left-hand',  'Left-arm fast'),
-- KKR (25-32)
(25, 'Shreyas Iyer',        29, 'Batsman',      41,  2015, 'Indian',        'Right-hand', NULL),
(26, 'Sunil Narine',        35, 'All-rounder',  74,  2012, 'West Indian',   'Right-hand', 'Off spin'),
(27, 'Andre Russell',       36, 'All-rounder',  112, 2012, 'West Indian',   'Right-hand', 'Right-arm fast'),
(28, 'Nitish Rana',         30, 'Batsman',      81,  2017, 'Indian',        'Left-hand',  NULL),
(29, 'Venkatesh Iyer',      29, 'All-rounder',  9,   2021, 'Indian',        'Left-hand',  'Right-arm medium'),
(30, 'Mitchell Starc',      34, 'Bowler',       56,  2012, 'Australian',    'Left-hand',  'Left-arm fast'),
(31, 'Rinku Singh',         26, 'Batsman',      83,  2018, 'Indian',        'Left-hand',  NULL),
(32, 'Varun Chakravarthy',  32, 'Bowler',       96,  2019, 'Indian',        'Right-hand', 'Mystery spin'),
-- DC (33-40)
(33, 'Rishabh Pant',        26, 'Wicketkeeper', 17,  2016, 'Indian',        'Left-hand',  NULL),
(34, 'David Warner',        37, 'Batsman',      37,  2009, 'Australian',    'Left-hand',  NULL),
(35, 'Axar Patel',          30, 'All-rounder',  20,  2014, 'Indian',        'Left-hand',  'Left-arm spin'),
(36, 'Prithvi Shaw',        24, 'Batsman',      100, 2018, 'Indian',        'Right-hand', NULL),
(37, 'Shardul Thakur',      32, 'All-rounder',  54,  2015, 'Indian',        'Right-hand', 'Right-arm medium'),
(38, 'Anrich Nortje',       30, 'Bowler',       86,  2020, 'South African', 'Right-hand', 'Right-arm fast'),
(39, 'Jake Fraser-McGurk',  22, 'Batsman',      16,  2024, 'Australian',    'Right-hand', NULL),
(40, 'Kuldeep Yadav',       29, 'Bowler',       23,  2019, 'Indian',        'Left-hand',  'Left-arm wrist spin'),
-- PBKS (41-48)
(41, 'Shikhar Dhawan',      38, 'Batsman',      25,  2008, 'Indian',        'Left-hand',  NULL),
(42, 'Arshdeep Singh',      25, 'Bowler',       2,   2019, 'Indian',        'Left-hand',  'Left-arm fast'),
(43, 'Liam Livingstone',    30, 'All-rounder',  35,  2019, 'English',       'Right-hand', 'Leg spin'),
(44, 'Jonny Bairstow',      34, 'Wicketkeeper', 48,  2018, 'English',       'Right-hand', NULL),
(45, 'Sam Curran',          26, 'All-rounder',  58,  2018, 'English',       'Left-hand',  'Left-arm medium'),
(46, 'Rilee Rossouw',       34, 'Batsman',      19,  2017, 'South African', 'Left-hand',  NULL),
(47, 'Nathan Ellis',        28, 'Bowler',       63,  2022, 'Australian',    'Right-hand', 'Right-arm fast'),
(48, 'Kagiso Rabada',       29, 'Bowler',       84,  2017, 'South African', 'Right-hand', 'Right-arm fast'),
-- RR (49-56)
(49, 'Sanju Samson',        29, 'Wicketkeeper', 99,  2013, 'Indian',        'Right-hand', NULL),
(50, 'Jos Buttler',         33, 'Wicketkeeper', 64,  2016, 'English',       'Right-hand', NULL),
(51, 'Yashasvi Jaiswal',    22, 'Batsman',      24,  2023, 'Indian',        'Left-hand',  NULL),
(52, 'Rashid Khan',         25, 'Bowler',       22,  2017, 'Afghan',        'Right-hand', 'Leg spin'),
(53, 'Trent Boult RR',      35, 'Bowler',       171, 2018, 'New Zealander', 'Right-hand', 'Left-arm fast'),
(54, 'Devdutt Padikkal',    23, 'Batsman',      1,   2020, 'Indian',        'Left-hand',  NULL),
(55, 'Shimron Hetmyer',     27, 'Batsman',      6,   2018, 'West Indian',   'Left-hand',  NULL),
(56, 'Yuzvendra Chahal RR', 33, 'Bowler',       144, 2014, 'Indian',        'Right-hand', 'Leg spin'),
-- SRH (57-64)
(57, 'Heinrich Klaasen',    32, 'Wicketkeeper', 55,  2016, 'South African', 'Right-hand', NULL),
(58, 'Abhishek Sharma',     23, 'All-rounder',  4,   2019, 'Indian',        'Left-hand',  'Left-arm spin'),
(59, 'Pat Cummins',         30, 'Bowler',       30,  2011, 'Australian',    'Right-hand', 'Right-arm fast'),
(60, 'Aiden Markram',       29, 'Batsman',      68,  2019, 'South African', 'Right-hand', NULL),
(61, 'T Natarajan',         33, 'Bowler',       26,  2017, 'Indian',        'Left-hand',  'Left-arm fast'),
(62, 'Marco Jansen',        24, 'All-rounder',  11,  2021, 'South African', 'Left-hand',  'Left-arm fast'),
(63, 'Mayank Agarwal',      33, 'Batsman',      77,  2018, 'Indian',        'Right-hand', NULL),
(64, 'Bhuvneshwar Kumar',   34, 'Bowler',       79,  2011, 'Indian',        'Right-hand', 'Right-arm medium'),
-- LSG (65-72)
(65, 'KL Rahul',            32, 'Wicketkeeper', 85,  2014, 'Indian',        'Right-hand', NULL),
(66, 'Nicholas Pooran',     28, 'Wicketkeeper', 28,  2019, 'West Indian',   'Left-hand',  NULL),
(67, 'Quinton de Kock',     31, 'Wicketkeeper', 21,  2018, 'South African', 'Left-hand',  NULL),
(68, 'Avesh Khan',          27, 'Bowler',       36,  2018, 'Indian',        'Right-hand', 'Right-arm fast'),
(69, 'Krunal Pandya',       33, 'All-rounder',  42,  2016, 'Indian',        'Left-hand',  'Left-arm spin'),
(70, 'Marcus Stoinis',      34, 'All-rounder',  60,  2018, 'Australian',    'Right-hand', 'Right-arm medium'),
(71, 'Ravi Bishnoi',        23, 'Bowler',       10,  2021, 'Indian',        'Right-hand', 'Leg spin'),
(72, 'Mohsin Khan',         24, 'Bowler',       43,  2022, 'Indian',        'Left-hand',  'Left-arm fast'),
-- GT (73-80)
(73, 'Shubman Gill',        24, 'Batsman',      39,  2019, 'Indian',        'Right-hand', NULL),
(74, 'Hardik Pandya GT',    30, 'All-rounder',  201, 2015, 'Indian',        'Right-hand', 'Right-arm medium'),
(75, 'Rashid Khan GT',      25, 'Bowler',       187, 2017, 'Afghan',        'Right-hand', 'Leg spin'),
(76, 'David Miller',        34, 'Batsman',      40,  2013, 'South African', 'Right-hand', NULL),
(77, 'Mohammed Shami',      33, 'Bowler',       202, 2013, 'Indian',        'Right-hand', 'Right-arm fast'),
(78, 'Wriddhiman Saha',     39, 'Wicketkeeper', 203, 2010, 'Indian',        'Right-hand', NULL),
(79, 'Darshan Nalkande',    26, 'Bowler',       34,  2022, 'Indian',        'Right-hand', 'Right-arm fast'),
(80, 'Vijay Shankar',       33, 'All-rounder',  204, 2019, 'Indian',        'Right-hand', 'Right-arm medium');

-- ============================================================
-- DATA: Staff
-- ============================================================
INSERT INTO Staff (staff_id, team_id, name, salary, age, nationality, position) VALUES
(1,  1,  'Stephen Fleming',    500.00, 51, 'New Zealander', 'Head Coach'),
(2,  2,  'Mark Boucher',       450.00, 47, 'South African', 'Head Coach'),
(3,  3,  'Andy Flower',        420.00, 56, 'Zimbabwean',    'Head Coach'),
(4,  4,  'Chandrakant Pandit', 400.00, 59, 'Indian',        'Head Coach'),
(5,  5,  'Ricky Ponting',      480.00, 49, 'Australian',    'Head Coach'),
(6,  6,  'Trevor Bayliss',     350.00, 61, 'Australian',    'Head Coach'),
(7,  7,  'Kumar Sangakkara',   460.00, 46, 'Sri Lankan',    'Head Coach'),
(8,  8,  'Daniel Vettori',     390.00, 45, 'New Zealander', 'Head Coach'),
(9,  9,  'Justin Langer',      430.00, 53, 'Australian',    'Head Coach'),
(10, 10, 'Ashish Nehra',       380.00, 45, 'Indian',        'Head Coach'),
(11, 1,  'Eric Simmons',       250.00, 64, 'English',       'Bowling Coach'),
(12, 2,  'Shane Bond',         280.00, 49, 'New Zealander', 'Bowling Coach'),
(13, 3,  'Adam Griffith',      260.00, 46, 'Australian',    'Bowling Coach'),
(14, 4,  'Ryan ten Doeschate', 240.00, 43, 'Dutch',         'Batting Coach');

-- ============================================================
-- DATA: Contracts – Season 17
-- ============================================================
INSERT INTO Contract (team_id, player_id, season_no, salary) VALUES
(1, 1, 17, 1200.00), (1, 2, 17, 1100.00), (1, 3, 17, 1800.00),
(1, 4, 17,  800.00), (1, 5, 17,  700.00), (1, 6, 17,  600.00),
(1, 7, 17,  500.00), (1, 8, 17,  550.00),
(2,  9, 17, 1600.00), (2, 10, 17, 1200.00), (2, 11, 17, 1500.00),
(2, 12, 17, 1600.00), (2, 13, 17,  600.00), (2, 14, 17, 1400.00),
(2, 15, 17, 1500.00), (2, 16, 17,  700.00),
(3, 17, 17, 1500.00), (3, 18, 17,  900.00), (3, 19, 17, 1100.00),
(3, 20, 17,  800.00), (3, 21, 17,  700.00), (3, 22, 17,  600.00),
(3, 23, 17,  500.00), (3, 24, 17,  550.00),
(4, 25, 17, 1250.00), (4, 26, 17, 1400.00), (4, 27, 17, 1300.00),
(4, 28, 17,  700.00), (4, 29, 17,  800.00), (4, 30, 17, 1975.00),
(4, 31, 17,  550.00), (4, 32, 17,  900.00),
(5, 33, 17, 1600.00), (5, 34, 17,  900.00), (5, 35, 17,  900.00),
(5, 36, 17,  700.00), (5, 37, 17,  700.00), (5, 38, 17, 1000.00),
(5, 39, 17,  600.00), (5, 40, 17,  800.00),
(6, 41, 17,  800.00), (6, 42, 17,  600.00), (6, 43, 17,  850.00),
(6, 44, 17,  900.00), (6, 45, 17, 1850.00), (6, 46, 17,  700.00),
(6, 47, 17,  550.00), (6, 48, 17, 1400.00),
(7, 49, 17, 1800.00), (7, 50, 17, 1000.00), (7, 51, 17,  400.00),
(7, 52, 17, 1500.00), (7, 53, 17,  900.00), (7, 54, 17,  600.00),
(7, 55, 17,  700.00), (7, 56, 17,  500.00),
(8, 57, 17,  900.00), (8, 58, 17,  600.00), (8, 59, 17, 2400.00),
(8, 60, 17,  700.00), (8, 61, 17,  450.00), (8, 62, 17,  800.00),
(8, 63, 17,  600.00), (8, 64, 17,  900.00),
(9, 65, 17, 2100.00), (9, 66, 17, 1000.00), (9, 67, 17, 1200.00),
(9, 68, 17,  500.00), (9, 69, 17,  800.00), (9, 70, 17, 1100.00),
(9, 71, 17,  600.00), (9, 72, 17,  400.00),
(10, 73, 17, 1250.00), (10, 74, 17, 1800.00), (10, 75, 17, 1500.00),
(10, 76, 17,  900.00), (10, 77, 17, 1000.00), (10, 78, 17,  500.00),
(10, 79, 17,  400.00), (10, 80, 17,  600.00);

-- ============================================================
-- DATA: Contracts – Season 18
-- ============================================================
INSERT INTO Contract (team_id, player_id, season_no, salary) VALUES
(1, 1, 18, 1400.00), (1, 2, 18, 1300.00), (1, 3, 18, 2000.00),
(1, 4, 18,  900.00), (1, 5, 18,  800.00), (1, 6, 18,  700.00),
(1, 7, 18,  600.00), (1, 8, 18,  650.00),
(2,  9, 18, 1800.00), (2, 10, 18, 1400.00), (2, 11, 18, 1800.00),
(2, 12, 18, 1800.00), (2, 13, 18,  800.00), (2, 14, 18, 1600.00),
(2, 15, 18, 1600.00), (2, 16, 18,  800.00),
(3, 17, 18, 1700.00), (3, 18, 18, 1000.00), (3, 19, 18, 1200.00),
(3, 20, 18,  900.00), (3, 21, 18,  800.00), (3, 22, 18,  700.00),
(3, 23, 18,  600.00), (3, 24, 18,  650.00),
(4, 25, 18, 1400.00), (4, 26, 18, 1600.00), (4, 27, 18, 1400.00),
(4, 28, 18,  800.00), (4, 29, 18,  900.00), (4, 30, 18, 2200.00),
(4, 31, 18,  700.00), (4, 32, 18, 1000.00),
(5, 33, 18, 2100.00), (5, 34, 18, 1000.00), (5, 35, 18, 1100.00),
(5, 36, 18,  800.00), (5, 37, 18,  800.00), (5, 38, 18, 1100.00),
(5, 39, 18,  800.00), (5, 40, 18,  900.00),
(6, 41, 18,  900.00), (6, 42, 18,  800.00), (6, 43, 18, 1000.00),
(6, 44, 18, 1000.00), (6, 45, 18, 2000.00), (6, 46, 18,  800.00),
(6, 47, 18,  650.00), (6, 48, 18, 1600.00),
(7, 49, 18, 2000.00), (7, 50, 18, 1200.00), (7, 51, 18,  600.00),
(7, 52, 18, 1700.00), (7, 53, 18, 1000.00), (7, 54, 18,  700.00),
(7, 55, 18,  800.00), (7, 56, 18,  600.00),
(8, 57, 18, 1100.00), (8, 58, 18,  700.00), (8, 59, 18, 2600.00),
(8, 60, 18,  800.00), (8, 61, 18,  600.00), (8, 62, 18,  900.00),
(8, 63, 18,  700.00), (8, 64, 18, 1000.00),
(9, 65, 18, 2300.00), (9, 66, 18, 1200.00), (9, 67, 18, 1400.00),
(9, 68, 18,  600.00), (9, 69, 18,  900.00), (9, 70, 18, 1200.00),
(9, 71, 18,  700.00), (9, 72, 18,  500.00),
(10, 73, 18, 1400.00), (10, 74, 18, 2000.00), (10, 75, 18, 1700.00),
(10, 76, 18, 1000.00), (10, 77, 18, 1200.00), (10, 78, 18,  600.00),
(10, 79, 18,  500.00), (10, 80, 18,  700.00);

-- ============================================================
-- DATA: Team Captains – Season 17
-- ============================================================
INSERT INTO Team_Captain (team_id, player_id, season_no) VALUES
(1,  1,  17),
(2,  11, 17),
(3,  17, 17),
(4,  25, 17),
(5,  33, 17),
(6,  41, 17),
(7,  49, 17),
(8,  59, 17),
(9,  65, 17),
(10, 73, 17);

-- ============================================================
-- DATA: Team Captains – Season 18
-- ============================================================
INSERT INTO Team_Captain (team_id, player_id, season_no) VALUES
(1,  2,  18),
(2,  9,  18),
(3,  17, 18),
(4,  25, 18),
(5,  35, 18),
(6,  45, 18),
(7,  49, 18),
(8,  57, 18),
(9,  65, 18),
(10, 73, 18);

-- ============================================================
-- DATA: Matches – Season 17
-- ============================================================
INSERT INTO Matches (match_id, season_no, match_no, match_type, match_date, team1, team2, winner, venue) VALUES
(1,  17, 1,  'League',      '2024-03-22 19:30:00', 2,  3,  2,  2),
(2,  17, 2,  'League',      '2024-03-23 19:30:00', 1,  4,  1,  4),
(3,  17, 3,  'League',      '2024-03-24 15:30:00', 9,  5,  9,  5),
(4,  17, 4,  'League',      '2024-03-24 19:30:00', 7,  10, 7,  1),
(5,  17, 5,  'League',      '2024-03-25 19:30:00', 6,  8,  8,  6),
(6,  17, 6,  'League',      '2024-03-26 19:30:00', 3,  4,  4,  3),
(7,  17, 7,  'League',      '2024-03-27 19:30:00', 1,  2,  1,  2),
(8,  17, 8,  'League',      '2024-03-28 19:30:00', 5,  7,  7,  7),
(9,  17, 63, 'Qualifier 1', '2024-05-21 19:30:00', 1,  4,  1,  4),
(10, 17, 64, 'Eliminator',  '2024-05-22 19:30:00', 7,  10, 7,  5),
(11, 17, 65, 'Qualifier 2', '2024-05-24 19:30:00', 4,  7,  4,  4),
(12, 17, 66, 'Final',       '2024-05-26 19:30:00', 1,  4,  1,  1);

-- ============================================================
-- DATA: Matches – Season 18
-- ============================================================
INSERT INTO Matches (match_id, season_no, match_no, match_type, match_date, team1, team2, winner, venue) VALUES
(13, 18, 1,  'League',      '2025-03-22 19:30:00', 4,  8,  4,  4),
(14, 18, 2,  'League',      '2025-03-23 19:30:00', 2,  6,  2,  2),
(15, 18, 3,  'League',      '2025-03-24 15:30:00', 7,  3,  7,  7),
(16, 18, 4,  'League',      '2025-03-24 19:30:00', 9,  1,  9,  1),
(17, 18, 5,  'League',      '2025-03-25 19:30:00', 10, 5,  10, 5),
(18, 18, 6,  'League',      '2025-03-26 19:30:00', 6,  2,  2,  2),
(19, 18, 7,  'League',      '2025-03-27 19:30:00', 3,  9,  9,  3),
(20, 18, 8,  'League',      '2025-03-28 19:30:00', 1,  4,  4,  4),
(21, 18, 63, 'Qualifier 1', '2025-05-20 19:30:00', 4,  9,  4,  4),
(22, 18, 64, 'Eliminator',  '2025-05-21 19:30:00', 2,  7,  7,  2),
(23, 18, 65, 'Qualifier 2', '2025-05-23 19:30:00', 9,  7,  9,  7),
(24, 18, 66, 'Final',       '2025-05-25 19:30:00', 4,  9,  4,  5);

-- ============================================================
-- DATA: Match Summaries – Season 17
-- ============================================================
INSERT INTO Match_Summary (match_id, season_no, toss_winner, decision, win_by_runs, win_by_wickets, player_of_match) VALUES
(1,  17, 2,  'Bat',   NULL, 4,    10),
(2,  17, 4,  'Field', NULL, 6,    2),
(3,  17, 9,  'Bat',   21,   NULL, 65),
(4,  17, 10, 'Field', NULL, 3,    52),
(5,  17, 8,  'Bat',   15,   NULL, 57),
(6,  17, 3,  'Field', NULL, 5,    26),
(7,  17, 1,  'Bat',   NULL, 7,    11),
(8,  17, 5,  'Field', NULL, 4,    49),
(9,  17, 1,  'Bat',   NULL, 8,    2),
(10, 17, 10, 'Field', 12,   NULL, 52),
(11, 17, 4,  'Bat',   NULL, 5,    25),
(12, 17, 1,  'Field', NULL, 6,    3);

-- ============================================================
-- DATA: Match Summaries – Season 18
-- ============================================================
INSERT INTO Match_Summary (match_id, season_no, toss_winner, decision, win_by_runs, win_by_wickets, player_of_match) VALUES
(13, 18, 8,  'Field', NULL, 6,    26),
(14, 18, 2,  'Bat',   NULL, 7,    12),
(15, 18, 7,  'Bat',   18,   NULL, 51),
(16, 18, 1,  'Field', NULL, 4,    65),
(17, 18, 10, 'Bat',   25,   NULL, 73),
(18, 18, 6,  'Field', NULL, 5,    10),
(19, 18, 9,  'Bat',   NULL, 3,    66),
(20, 18, 4,  'Field', NULL, 6,    25),
(21, 18, 4,  'Bat',   NULL, 7,    31),
(22, 18, 7,  'Field', 10,   NULL, 52),
(23, 18, 9,  'Bat',   NULL, 4,    65),
(24, 18, 4,  'Bat',   NULL, 5,    25);

-- ============================================================
-- DATA: Innings – Season 17
-- ============================================================
INSERT INTO Innings (innings_id, match_id, season_no, innings_no, batting_team, runs, wickets, overs) VALUES
(1,  1,  17, 1, 3,  156, 10, 19.3),
(2,  1,  17, 2, 2,  157,  6, 18.2),
(3,  2,  17, 1, 4,  176,  7, 20.0),
(4,  2,  17, 2, 1,  179,  4, 19.1),
(5,  3,  17, 1, 9,  200,  5, 20.0),
(6,  3,  17, 2, 5,  179,  9, 20.0),
(7,  4,  17, 1, 7,  151,  8, 20.0),
(8,  4,  17, 2, 10, 152,  7, 19.4),
(9,  5,  17, 1, 6,  148,  9, 20.0),
(10, 5,  17, 2, 8,  163,  5, 19.2),
(11, 6,  17, 1, 3,  162,  8, 20.0),
(12, 6,  17, 2, 4,  165,  5, 19.3),
(13, 7,  17, 1, 2,  168,  6, 20.0),
(14, 7,  17, 2, 1,  171,  3, 18.4),
(15, 8,  17, 1, 5,  144,  8, 20.0),
(16, 8,  17, 2, 7,  148,  6, 19.2),
(17, 9,  17, 1, 1,  182,  5, 20.0),
(18, 9,  17, 2, 4,  174,  7, 20.0),
(19, 10, 17, 1, 7,  155,  7, 20.0),
(20, 10, 17, 2, 10, 143, 10, 19.1),
(21, 11, 17, 1, 4,  178,  6, 20.0),
(22, 11, 17, 2, 7,  173,  8, 20.0),
(23, 12, 17, 1, 1,  177,  5, 20.0),
(24, 12, 17, 2, 4,  171,  9, 20.0);

-- ============================================================
-- DATA: Innings – Season 18
-- ============================================================
INSERT INTO Innings (innings_id, match_id, season_no, innings_no, batting_team, runs, wickets, overs) VALUES
(25, 13, 18, 1, 8,  155,  8, 20.0),
(26, 13, 18, 2, 4,  158,  4, 18.3),
(27, 14, 18, 1, 2,  192,  4, 20.0),
(28, 14, 18, 2, 6,  185,  7, 20.0),
(29, 15, 18, 1, 7,  174,  6, 20.0),
(30, 15, 18, 2, 3,  156,  9, 20.0),
(31, 16, 18, 1, 9,  161,  8, 20.0),
(32, 16, 18, 2, 1,  157,  7, 20.0),
(33, 17, 18, 1, 10, 205,  4, 20.0),
(34, 17, 18, 2, 5,  180,  9, 20.0),
(35, 18, 18, 1, 6,  158,  7, 20.0),
(36, 18, 18, 2, 2,  162,  5, 19.1),
(37, 19, 18, 1, 3,  148,  9, 20.0),
(38, 19, 18, 2, 9,  151,  7, 19.3),
(39, 20, 18, 1, 1,  160,  7, 20.0),
(40, 20, 18, 2, 4,  163,  4, 18.2),
(41, 21, 18, 1, 4,  188,  5, 20.0),
(42, 21, 18, 2, 9,  181,  8, 20.0),
(43, 22, 18, 1, 2,  145,  9, 20.0),
(44, 22, 18, 2, 7,  155,  6, 19.1),
(45, 23, 18, 1, 9,  170,  6, 20.0),
(46, 23, 18, 2, 7,  166,  7, 20.0),
(47, 24, 18, 1, 4,  196,  5, 20.0),
(48, 24, 18, 2, 9,  191,  9, 20.0);

-- ============================================================
-- DATA: Batting Scores – Season 17
-- ============================================================
INSERT INTO Batting_Score (innings_id, player_id, runs, balls, fours, sixes, is_out, dismissal) VALUES
-- Inn 1 (RCB batting)
(1, 17, 72, 53, 6, 3, 1, 'caught'),
(1, 18, 45, 38, 4, 1, 1, 'bowled'),
(1, 19, 28, 20, 2, 1, 1, 'lbw'),
-- Inn 2 (MI batting)
(2,  9, 68, 44, 7, 3, 0, NULL),
(2, 11, 32, 21, 2, 2, 1, 'caught'),
(2, 12, 25, 18, 1, 1, 1, 'run out'),
-- Inn 3 (KKR batting)
(3, 25, 52, 40, 4, 2, 1, 'bowled'),
(3, 26, 40, 23, 2, 3, 0, NULL),
(3, 31, 30, 19, 3, 1, 1, 'caught'),
-- Inn 4 (CSK batting)
(4,  2, 92, 58, 8, 4, 0, NULL),
(4,  1, 18, 12, 1, 1, 0, NULL),
(4,  3, 22, 15, 2, 0, 1, 'caught'),
-- Inn 5 (LSG batting)
(5, 65, 89, 52, 8, 5, 0, NULL),
(5, 67, 35, 28, 3, 1, 1, 'lbw'),
(5, 71, 10,  9, 1, 0, 1, 'bowled'),
-- Inn 6 (DC batting)
(6, 33, 42, 35, 3, 2, 1, 'stumped'),
(6, 35, 24, 18, 2, 0, 1, 'caught'),
-- Inn 7 (RR batting)
(7, 49, 71, 52, 5, 3, 1, 'run out'),
(7, 51, 38, 26, 3, 1, 1, 'caught'),
(7, 50, 22, 15, 1, 1, 0, NULL),
-- Inn 8 (GT batting)
(8, 73, 55, 41, 4, 2, 0, NULL),
(8, 76, 12, 10, 1, 0, 1, 'caught'),
-- Inn 9 (PBKS batting)
(9, 41, 62, 48, 6, 2, 1, 'bowled'),
(9, 43, 35, 24, 3, 1, 1, 'caught'),
-- Inn 10 (SRH batting)
(10, 57, 58, 40, 5, 2, 0, NULL),
(10, 60, 44, 32, 3, 1, 1, 'caught'),
(10, 58, 30, 20, 2, 1, 1, 'bowled'),
-- Inn 11 (RCB batting)
(11, 17, 55, 42, 5, 2, 1, 'caught'),
(11, 19, 38, 27, 3, 1, 1, 'bowled'),
-- Inn 12 (KKR batting)
(12, 25, 68, 50, 6, 3, 0, NULL),
(12, 26, 42, 30, 3, 2, 0, NULL),
(12, 27, 30, 18, 2, 2, 1, 'caught'),
-- Inn 13 (MI batting)
(13,  9, 65, 45, 6, 2, 0, NULL),
(13, 14, 45, 30, 4, 1, 1, 'caught'),
-- Inn 14 (CSK batting)
(14,  2, 72, 52, 7, 3, 0, NULL),
(14,  1, 20, 14, 2, 0, 0, NULL),
-- Inn 15 (DC batting)
(15, 33, 48, 38, 4, 1, 1, 'caught'),
(15, 36, 30, 22, 2, 1, 1, 'bowled'),
-- Inn 16 (RR batting)
(16, 49, 55, 40, 4, 2, 0, NULL),
(16, 51, 44, 30, 4, 1, 1, 'lbw'),
-- Inn 17 (CSK batting)
(17,  2, 88, 55, 8, 4, 0, NULL),
(17,  1, 18, 12, 1, 1, 0, NULL),
-- Inn 18 (KKR batting)
(18, 25, 52, 40, 4, 2, 1, 'bowled'),
(18, 26, 35, 22, 2, 2, 0, NULL),
-- Inn 19 (RR batting)
(19, 49, 71, 52, 5, 3, 1, 'run out'),
(19, 51, 38, 26, 3, 1, 1, 'caught'),
-- Inn 20 (GT batting)
(20, 73, 62, 44, 5, 2, 0, NULL),
(20, 76, 28, 20, 2, 1, 1, 'caught'),
-- Inn 21 (KKR batting)
(21, 25, 88, 54, 8, 4, 0, NULL),
(21, 26, 55, 38, 4, 3, 1, 'caught'),
(21, 31, 22, 15, 2, 0, 1, 'bowled'),
-- Inn 22 (RR batting)
(22, 49, 44, 34, 4, 1, 0, NULL),
(22, 51, 66, 48, 6, 2, 1, 'run out'),
-- Inn 23 (CSK batting)
(23,  2, 96, 60, 9, 5, 0, NULL),
(23,  3, 35, 25, 3, 1, 1, 'caught'),
-- Inn 24 (KKR batting)
(24, 25, 72, 48, 6, 3, 0, NULL),
(24, 27, 55, 35, 5, 2, 1, 'caught');

-- ============================================================
-- DATA: Batting Scores – Season 18
-- ============================================================
INSERT INTO Batting_Score (innings_id, player_id, runs, balls, fours, sixes, is_out, dismissal) VALUES
-- Inn 25 (SRH batting)
(25, 57, 48, 36, 4, 1, 1, 'caught'),
(25, 62, 32, 24, 2, 1, 1, 'bowled'),
-- Inn 26 (KKR batting)
(26, 25, 78, 50, 7, 4, 0, NULL),
(26, 26, 35, 22, 2, 2, 0, NULL),
(26, 31, 22, 15, 2, 0, 1, 'caught'),
-- Inn 27 (MI batting)
(27,  9, 95, 58, 9, 5, 0, NULL),
(27, 12, 52, 36, 4, 2, 1, 'caught'),
-- Inn 28 (PBKS batting)
(28, 41, 45, 34, 4, 1, 1, 'bowled'),
(28, 44, 38, 28, 3, 1, 1, 'caught'),
-- Inn 29 (RR batting)
(29, 49, 82, 55, 7, 4, 0, NULL),
(29, 51, 44, 30, 4, 1, 1, 'lbw'),
-- Inn 30 (RCB batting)
(30, 17, 55, 42, 5, 2, 1, 'caught'),
(30, 19, 36, 27, 3, 1, 1, 'bowled'),
-- Inn 31 (LSG batting)
(31, 65, 60, 44, 5, 2, 0, NULL),
(31, 68, 14, 12, 1, 0, 1, 'bowled'),
-- Inn 32 (CSK batting)
(32,  1, 20, 14, 2, 0, 0, NULL),
(32,  2, 55, 40, 4, 2, 1, 'caught'),
-- Inn 33 (GT batting)
(33, 73, 110, 65, 10, 6, 0, NULL),
(33, 76,  42, 30,  4, 1, 1, 'run out'),
-- Inn 34 (DC batting)
(34, 33, 68, 46, 6, 3, 1, 'caught'),
(34, 38,  8,  7, 0, 0, 1, 'bowled'),
-- Inn 35 (PBKS batting)
(35, 46, 40, 28, 3, 1, 1, 'caught'),
(35, 44, 30, 22, 2, 0, 1, 'bowled'),
-- Inn 36 (MI batting)
(36,  9, 88, 52, 8, 4, 0, NULL),
(36, 10, 12, 10, 1, 0, 0, NULL),
-- Inn 37 (RCB batting)
(37, 17, 38, 30, 3, 1, 1, 'bowled'),
(37, 18, 22, 18, 2, 0, 1, 'caught'),
-- Inn 38 (LSG batting)
(38, 65, 65, 45, 5, 3, 0, NULL),
(38, 70, 28, 20, 2, 1, 1, 'caught'),
-- Inn 39 (CSK batting)
(39,  2, 48, 38, 4, 1, 1, 'caught'),
(39,  4, 20, 16, 2, 0, 1, 'bowled'),
-- Inn 40 (KKR batting)
(40, 25, 72, 48, 6, 3, 0, NULL),
(40, 27, 44, 28, 3, 2, 1, 'caught'),
-- Inn 41 (KKR batting)
(41, 25, 88, 54, 8, 4, 0, NULL),
(41, 26, 55, 38, 4, 3, 1, 'caught'),
-- Inn 42 (LSG batting)
(42, 65, 44, 34, 4, 1, 0, NULL),
(42, 70, 32, 25, 2, 1, 1, 'bowled'),
-- Inn 43 (MI batting)
(43,  9, 35, 30, 3, 1, 1, 'caught'),
(43, 12, 48, 36, 4, 2, 1, 'bowled'),
-- Inn 44 (RR batting)
(44, 49, 66, 48, 6, 2, 1, 'run out'),
(44, 52,  8,  6, 0, 0, 0, NULL),
-- Inn 45 (LSG batting)
(45, 65, 75, 52, 6, 3, 0, NULL),
(45, 68, 18, 14, 1, 0, 1, 'caught'),
-- Inn 46 (RR batting)
(46, 49, 50, 38, 4, 2, 1, 'caught'),
(46, 51, 44, 32, 3, 1, 1, 'bowled'),
-- Inn 47 (KKR batting)
(47, 25, 96, 60, 9, 5, 0, NULL),
(47, 27, 55, 35, 5, 2, 1, 'caught'),
-- Inn 48 (LSG batting)
(48, 65, 48, 38, 4, 1, 1, 'caught'),
(48, 70, 35, 28, 3, 1, 1, 'bowled');

-- ============================================================
-- DATA: Bowling Scores – Season 17
-- ============================================================
INSERT INTO Bowling_Score (innings_id, player_id, overs, maidens, wickets, runs_conceded) VALUES
-- Inn 1 (MI bowls)
(1, 10, 4.0, 0, 3, 26),
(1, 11, 3.0, 0, 2, 28),
(1, 13, 2.0, 0, 0, 22),
-- Inn 2 (RCB bowls)
(2, 20, 4.0, 0, 2, 28),
(2, 22, 4.0, 0, 2, 28),
(2, 24, 3.0, 0, 1, 30),
-- Inn 3 (CSK bowls)
(3,  3, 4.0, 0, 2, 32),
(3,  4, 3.0, 0, 1, 30),
-- Inn 4 (KKR bowls)
(4, 26, 4.0, 0, 1, 32),
(4, 32, 3.0, 0, 1, 28),
-- Inn 5 (DC bowls)
(5, 38, 4.0, 0, 2, 42),
(5, 37, 3.0, 0, 1, 34),
-- Inn 6 (LSG bowls)
(6, 71, 4.0, 0, 2, 35),
(6, 68, 3.0, 0, 0, 28),
-- Inn 7 (GT bowls)
(7, 77, 4.0, 1, 3, 22),
(7, 80, 3.0, 0, 1, 28),
-- Inn 8 (RR bowls)
(8, 52, 4.0, 0, 2, 38),
(8, 56, 3.4, 0, 1, 36),
-- Inn 9 (SRH bowls)
(9, 64, 4.0, 0, 2, 30),
(9, 61, 3.0, 0, 1, 26),
-- Inn 10 (PBKS bowls)
(10, 48, 4.0, 0, 2, 34),
(10, 42, 3.0, 0, 1, 28),
-- Inn 11 (KKR bowls)
(11, 26, 4.0, 1, 2, 24),
(11, 32, 3.0, 0, 1, 28),
-- Inn 12 (RCB bowls)
(12, 22, 4.0, 1, 3, 26),
(12, 20, 3.0, 0, 1, 28),
-- Inn 13 (CSK bowls)
(13,  3, 4.0, 1, 2, 24),
(13,  4, 3.0, 0, 1, 28),
-- Inn 14 (MI bowls)
(14, 10, 4.0, 1, 3, 22),
(14, 15, 3.0, 0, 1, 28),
-- Inn 15 (RR bowls)
(15, 52, 4.0, 1, 3, 26),
(15, 56, 3.0, 0, 1, 30),
-- Inn 16 (DC bowls)
(16, 40, 4.0, 0, 2, 32),
(16, 35, 3.0, 0, 1, 28),
-- Inn 17 (KKR bowls)
(17, 32, 4.0, 0, 2, 38),
(17, 26, 3.0, 0, 1, 28),
-- Inn 18 (CSK bowls)
(18,  7, 4.0, 0, 2, 32),
(18,  3, 3.0, 0, 1, 24),
-- Inn 19 (GT bowls)
(19, 77, 4.0, 0, 2, 40),
(19, 79, 3.0, 0, 1, 30),
-- Inn 20 (RR bowls)
(20, 52, 4.0, 0, 2, 34),
(20, 56, 3.0, 0, 1, 28),
-- Inn 21 (RR bowls)
(21, 52, 4.0, 1, 3, 22),
(21, 56, 3.0, 0, 1, 28),
-- Inn 22 (KKR bowls)
(22, 26, 4.0, 0, 2, 32),
(22, 32, 3.0, 0, 1, 28),
-- Inn 23 (KKR bowls)
(23, 26, 4.0, 0, 2, 38),
(23, 32, 3.0, 0, 1, 28),
-- Inn 24 (CSK bowls)
(24,  7, 4.0, 1, 3, 22),
(24,  3, 3.0, 0, 1, 24);

-- ============================================================
-- DATA: Bowling Scores – Season 18
-- ============================================================
INSERT INTO Bowling_Score (innings_id, player_id, overs, maidens, wickets, runs_conceded) VALUES
-- Inn 25 (KKR bowls)
(25, 30, 4.0, 0, 2, 28),
(25, 32, 3.0, 0, 1, 32),
-- Inn 26 (SRH bowls)
(26, 62, 4.0, 0, 2, 36),
(26, 64, 3.0, 0, 1, 28),
-- Inn 27 (PBKS bowls)
(27, 48, 4.0, 0, 1, 38),
(27, 42, 3.0, 0, 2, 30),
-- Inn 28 (MI bowls)
(28, 10, 4.0, 1, 3, 24),
(28, 15, 3.0, 0, 1, 28),
-- Inn 29 (RCB bowls)
(29, 20, 4.0, 0, 1, 35),
(29, 22, 3.0, 0, 1, 28),
-- Inn 30 (RR bowls)
(30, 52, 4.0, 1, 3, 28),
(30, 56, 3.0, 0, 1, 30),
-- Inn 31 (CSK bowls)
(31,  3, 4.0, 0, 2, 30),
(31,  7, 3.0, 0, 1, 28),
-- Inn 32 (LSG bowls)
(32, 71, 4.0, 0, 2, 36),
(32, 72, 3.0, 0, 1, 28),
-- Inn 33 (DC bowls)
(33, 40, 4.0, 0, 2, 42),
(33, 38, 3.0, 0, 1, 36),
-- Inn 34 (GT bowls)
(34, 77, 4.0, 0, 2, 40),
(34, 79, 3.0, 0, 1, 36),
-- Inn 35 (MI bowls)
(35, 10, 4.0, 0, 2, 28),
(35, 11, 3.0, 0, 1, 32),
-- Inn 36 (PBKS bowls)
(36, 48, 4.0, 1, 3, 20),
(36, 42, 3.0, 0, 1, 28),
-- Inn 37 (LSG bowls)
(37, 71, 4.0, 0, 2, 32),
(37, 68, 3.0, 0, 1, 28),
-- Inn 38 (RCB bowls)
(38, 20, 4.0, 1, 3, 26),
(38, 22, 3.0, 0, 1, 28),
-- Inn 39 (KKR bowls)
(39, 32, 4.0, 0, 1, 38),
(39, 26, 3.0, 0, 2, 34),
-- Inn 40 (CSK bowls)
(40,  7, 4.0, 1, 3, 22),
(40,  3, 3.0, 0, 1, 24),
-- Inn 41 (LSG bowls)
(41, 71, 4.0, 0, 2, 40),
(41, 68, 3.0, 0, 1, 36),
-- Inn 42 (KKR bowls)
(42, 32, 4.0, 0, 2, 44),
(42, 26, 3.0, 0, 1, 36),
-- Inn 43 (RR bowls)
(43, 52, 4.0, 1, 3, 22),
(43, 56, 3.0, 0, 1, 28),
-- Inn 44 (MI bowls)
(44, 10, 4.0, 0, 2, 28),
(44, 15, 3.0, 0, 1, 32),
-- Inn 45 (RR bowls)
(45, 52, 4.0, 0, 2, 36),
(45, 56, 3.0, 0, 1, 28),
-- Inn 46 (LSG bowls)
(46, 71, 4.0, 1, 3, 24),
(46, 68, 3.0, 0, 1, 28),
-- Inn 47 (LSG bowls)
(47, 71, 4.0, 0, 2, 44),
(47, 72, 3.0, 0, 1, 36),
-- Inn 48 (KKR bowls)
(48, 32, 4.0, 0, 2, 42),
(48, 26, 3.0, 0, 1, 34);

-- ============================================================
-- DATA: Awards
-- ============================================================
INSERT INTO Awards (award_id, award_name, player_id, season_no) VALUES
(1, 'Orange Cap',           2,  17),
(2, 'Purple Cap',          10,  17),
(3, 'Most Valuable Player', 3,  17),
(4, 'Emerging Player',     51,  17),
(5, 'Orange Cap',          73,  18),
(6, 'Purple Cap',          52,  18),
(7, 'Most Valuable Player',25,  18),
(8, 'Emerging Player',     58,  18);

-- ============================================================
-- FINALIZE BOTH SEASONS
-- ============================================================
CALL update_nrr(17);
CALL update_nrr(18);
CALL finalize_season_winner(17);
CALL finalize_season_winner(18);

-- ============================================================
-- VERIFICATION QUERIES (uncomment to run)
-- ============================================================
-- SHOW TABLES;
-- SELECT * FROM v_points_table WHERE season_no = 17 ORDER BY points DESC, nrr DESC;
-- SELECT * FROM v_points_table WHERE season_no = 18 ORDER BY points DESC, nrr DESC;
-- SELECT * FROM v_match_schedule WHERE season_no = 17;
-- SELECT * FROM v_match_schedule WHERE season_no = 18;
-- CALL get_match_scorecard(1);
-- SELECT * FROM v_batting_stats ORDER BY total_runs DESC;
-- SELECT * FROM v_bowling_stats ORDER BY total_wickets DESC;
-- SELECT * FROM v_season_awards;
-- SELECT * FROM v_team_squad WHERE season_no = 17 AND team_id = 1;
-- SELECT * FROM Career_Statistics;