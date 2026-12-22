-- Use a fresh MySQL instance with no existing IPL_DB schema.
-- Import records.sql and admin_setup.sql next. See README for the import order.
CREATE DATABASE IPL_DB
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;
USE IPL_DB;

-- ============================================================
-- TABLES
-- ============================================================

CREATE TABLE Owner (
    owner_id    INT             AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(100)    NOT NULL,
    net_worth   DECIMAL(15,2),
    currency    VARCHAR(3)      DEFAULT 'USD',
    profession  VARCHAR(100),
    created_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    updated_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE Team (
    team_id     INT             AUTO_INCREMENT PRIMARY KEY,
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
    player_id       INT             AUTO_INCREMENT PRIMARY KEY,
    name            VARCHAR(100)    NOT NULL,
    age             INT             CHECK (age > 0),
    role            VARCHAR(50)     CHECK (role IN ('Batsman','Bowler','All-rounder','Wicketkeeper')),
    jersey_no       INT,
    registry_id     CHAR(8) UNIQUE,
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
    year            INT             NOT NULL UNIQUE,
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
    season_no   INT NOT NULL,
    PRIMARY KEY (team_id, season_no),
    FOREIGN KEY (team_id)   REFERENCES Team(team_id),
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);

CREATE TABLE Contract (
    team_id     INT,
    player_id   INT,
    season_no   INT NOT NULL,
    salary      DECIMAL(14,2) CHECK (salary > 0),
    PRIMARY KEY (team_id, player_id, season_no),
    UNIQUE (player_id,season_no),
    FOREIGN KEY (team_id)   REFERENCES Team(team_id),
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);

ALTER TABLE Team_Captain ADD FOREIGN KEY (team_id,player_id,season_no)
    REFERENCES Contract(team_id,player_id,season_no);

CREATE TABLE Stadium (
    stadium_id  INT             AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(100)    NOT NULL,
    capacity    INT             CHECK (capacity > 0),
    location    VARCHAR(100),
    city        VARCHAR(100),
    area        VARCHAR(100),
    image_url   VARCHAR(255)
);

CREATE TABLE Staff (
    staff_id    INT             AUTO_INCREMENT PRIMARY KEY,
    team_id     INT,
    name        VARCHAR(100)    NOT NULL,
    salary      DECIMAL(14,2),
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
    match_id    INT             AUTO_INCREMENT PRIMARY KEY,
    season_no   INT NOT NULL,
    match_no    INT,
    match_type  VARCHAR(24)     NOT NULL DEFAULT 'League'
                                CHECK (match_type IN (
                                    'League','Eliminator','Qualifier 1',
                                    'Qualifier 2','Final','Semi Final','Elimination Final','3rd Place Play-Off')),
    match_date  DATETIME,
    team1       INT NOT NULL,
    team2       INT NOT NULL,
    winner      INT,
    venue       INT,
    created_at  TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    status ENUM('Scheduled','Completed','No result') NOT NULL DEFAULT 'Scheduled',
    method VARCHAR(24),
    target_runs INT CHECK(target_runs > 0),
    target_overs DECIMAL(4,1) CHECK(target_overs > 0 AND target_overs <= 20 AND MOD(target_overs * 10,10) <= 5),
    final_season INT GENERATED ALWAYS AS (IF(match_type='Final',season_no,NULL)) STORED UNIQUE,
    UNIQUE (match_id,season_no),
    UNIQUE (season_no,match_no),
    CHECK (team1 <> team2),
    CHECK (winner IS NULL OR winner IN (team1,team2)),
    CHECK ((status='Completed') = (winner IS NOT NULL)),
    FOREIGN KEY (season_no) REFERENCES Season(season_no),
    FOREIGN KEY (team1)     REFERENCES Team(team_id),
    FOREIGN KEY (team2)     REFERENCES Team(team_id),
    FOREIGN KEY (winner)    REFERENCES Team(team_id),
    FOREIGN KEY (venue)     REFERENCES Stadium(stadium_id)
);

CREATE TABLE Match_Summary (
    match_id        INT NOT NULL,
    season_no       INT NOT NULL,
    toss_winner     INT,
    decision        VARCHAR(20) CHECK (decision IN ('Bat','Field')),
    win_by_runs     INT         DEFAULT NULL,
    win_by_wickets  INT         DEFAULT NULL,
    player_of_match INT         DEFAULT NULL,
    PRIMARY KEY (match_id, season_no),
    CHECK (win_by_runs IS NULL OR win_by_runs>0),
    CHECK (win_by_wickets IS NULL OR win_by_wickets BETWEEN 1 AND 10),
    CHECK (win_by_runs IS NULL OR win_by_wickets IS NULL),
    FOREIGN KEY (match_id,season_no) REFERENCES Matches(match_id,season_no),
    FOREIGN KEY (season_no)       REFERENCES Season(season_no),
    FOREIGN KEY (toss_winner)     REFERENCES Team(team_id),
    FOREIGN KEY (player_of_match) REFERENCES Player(player_id)
);

CREATE TABLE Innings (
    innings_id      INT             AUTO_INCREMENT PRIMARY KEY,
    match_id        INT NOT NULL,
    season_no       INT NOT NULL,
    innings_no      INT NOT NULL             CHECK (innings_no IN (1, 2)),
    batting_team    INT NOT NULL,
    runs            INT NOT NULL DEFAULT 0,
    wickets         INT NOT NULL DEFAULT 0,
    overs           DECIMAL(4,1) NOT NULL,
    miscounted      BOOLEAN NOT NULL DEFAULT FALSE,
    CHECK (overs>=0 AND MOD(overs*10,10)<=5 AND (overs<=20 OR (miscounted AND overs=20.1))),
    CHECK (runs>=0 AND wickets BETWEEN 0 AND 10 AND extras BETWEEN 0 AND runs),
    FOREIGN KEY (match_id,season_no) REFERENCES Matches(match_id,season_no),
    UNIQUE(match_id,batting_team),
    extras          INT NOT NULL DEFAULT 0,
    UNIQUE (match_id, innings_no),
    FOREIGN KEY (season_no)    REFERENCES Season(season_no),
    FOREIGN KEY (batting_team) REFERENCES Team(team_id)
);

CREATE TABLE Batting_Score (
    innings_id  INT,
    player_id   INT,
    runs        INT NOT NULL DEFAULT 0,
    balls       INT NOT NULL DEFAULT 0,
    fours       INT NOT NULL DEFAULT 0,
    sixes       INT NOT NULL DEFAULT 0,
    is_out      BOOLEAN NOT NULL DEFAULT 0,
    dismissal   VARCHAR(100),
    CHECK (runs>=0 AND balls>=0 AND fours>=0 AND sixes>=0 AND 4*fours+6*sixes<=runs),
    CHECK (is_out IN (0,1)),
    PRIMARY KEY (innings_id, player_id),
    FOREIGN KEY (innings_id) REFERENCES Innings(innings_id),
    FOREIGN KEY (player_id)  REFERENCES Player(player_id)
);

CREATE TABLE Bowling_Score (
    innings_id      INT,
    player_id       INT,
    overs           DECIMAL(4,1) NOT NULL,
    CHECK (overs>=0 AND overs<=4.1 AND MOD(overs*10,10)<=5),
    CHECK (wickets BETWEEN 0 AND 10 AND runs_conceded>=0 AND maidens BETWEEN 0 AND FLOOR(overs)
           AND wides>=0 AND no_balls>=0 AND wides+no_balls<=runs_conceded),
    maidens         INT NOT NULL DEFAULT 0,
    wickets         INT NOT NULL DEFAULT 0,
    runs_conceded   INT NOT NULL DEFAULT 0,
    wides           INT NOT NULL DEFAULT 0,
    no_balls        INT NOT NULL DEFAULT 0,
    PRIMARY KEY (innings_id, player_id),
    FOREIGN KEY (innings_id) REFERENCES Innings(innings_id),
    FOREIGN KEY (player_id)  REFERENCES Player(player_id)
);

CREATE TABLE Awards (
    award_id    INT             AUTO_INCREMENT PRIMARY KEY,
    award_name  VARCHAR(100)    NOT NULL,
    player_id   INT,
    season_no   INT NOT NULL,
    UNIQUE (award_name, season_no),
    FOREIGN KEY (player_id,season_no) REFERENCES Contract(player_id,season_no),
    FOREIGN KEY (player_id) REFERENCES Player(player_id),
    FOREIGN KEY (season_no) REFERENCES Season(season_no)
);


-- The roster and tie-break innings are independent of the two regulation innings.
CREATE TABLE Match_Player (
    match_id INT NOT NULL,
    team_id INT NOT NULL,
    player_id INT NOT NULL,
    PRIMARY KEY (match_id, player_id),
    FOREIGN KEY (match_id) REFERENCES Matches(match_id),
    FOREIGN KEY (team_id) REFERENCES Team(team_id),
    FOREIGN KEY (player_id) REFERENCES Player(player_id)
);

CREATE TABLE Super_Over (
    match_id INT NOT NULL,
    sequence_no INT NOT NULL CHECK(sequence_no>0),
    batting_team INT NOT NULL,
    runs INT NOT NULL CHECK(runs>=0),
    wickets INT NOT NULL CHECK(wickets BETWEEN 0 AND 2),
    legal_balls INT NOT NULL CHECK(legal_balls BETWEEN 0 AND 6),
    PRIMARY KEY(match_id,sequence_no),
    FOREIGN KEY(match_id) REFERENCES Matches(match_id),
    FOREIGN KEY(batting_team) REFERENCES Team(team_id)
);

CREATE INDEX idx_matches_season_date ON Matches(season_no, match_date);
CREATE INDEX idx_matches_home ON Matches(team1,season_no,match_date);
CREATE INDEX idx_matches_away ON Matches(team2,season_no,match_date);
CREATE INDEX idx_league ON Matches(match_type,status,season_no);
CREATE INDEX idx_squad ON Contract(team_id,season_no,player_id);
CREATE INDEX idx_innings_team ON Innings(batting_team,season_no,match_id);
CREATE INDEX idx_players_name ON Player(name);
CREATE INDEX idx_player_matches ON Match_Player(player_id,match_id);
CREATE INDEX idx_batting_player ON Batting_Score(player_id,innings_id,runs);
CREATE INDEX idx_bowling_player ON Bowling_Score(player_id,innings_id,wickets);

DELIMITER $$
-- Integer balls are the unit of arithmetic. Decimal overs are display notation.
CREATE FUNCTION balls_in(o DECIMAL(9,1)) RETURNS INT DETERMINISTIC NO SQL
RETURN IF(o>=0 AND MOD(o*10,10)<6, FLOOR(o)*6+MOD(o*10,10), NULL)$$

CREATE FUNCTION show_overs(b INT) RETURNS DECIMAL(9,1) DETERMINISTIC NO SQL
RETURN (b DIV 6)+MOD(b,6)*0.1$$

CREATE FUNCTION calc_economy(r INT,o DECIMAL(9,1)) RETURNS DECIMAL(10,2) DETERMINISTIC NO SQL
RETURN ROUND(6.0*r/NULLIF(balls_in(o),0),2)$$

CREATE FUNCTION calc_bowling_avg(r INT,w INT) RETURNS DECIMAL(10,2) DETERMINISTIC NO SQL
RETURN ROUND(r/NULLIF(w,0),2)$$

CREATE FUNCTION calc_strike_rate(r INT,b INT) RETURNS DECIMAL(10,2) DETERMINISTIC NO SQL
RETURN ROUND(100.0*r/NULLIF(b,0),2)$$

CREATE TRIGGER match_state_insert BEFORE INSERT ON Matches FOR EACH ROW
BEGIN
    IF NEW.winner IS NOT NULL THEN
        SET NEW.status='Completed';
    ELSEIF NEW.status='Completed' THEN
        SET NEW.status='Scheduled';
    END IF;
END$$

CREATE TRIGGER match_state_update BEFORE UPDATE ON Matches FOR EACH ROW
BEGIN
    IF (NEW.team1<>OLD.team1 OR NEW.team2<>OLD.team2) AND (
        EXISTS(SELECT 1 FROM Innings WHERE match_id=OLD.match_id)
        OR EXISTS(SELECT 1 FROM Match_Player WHERE match_id=OLD.match_id)
        OR EXISTS(SELECT 1 FROM Match_Summary WHERE match_id=OLD.match_id)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Reconcile scorecard before changing teams'; END IF;
    IF NOT (NEW.winner <=> OLD.winner) AND NEW.method IS NULL AND NEW.winner IS NOT NULL
        AND EXISTS(SELECT 1 FROM Innings a JOIN Innings b USING(match_id)
            WHERE a.match_id=NEW.match_id AND a.batting_team=NEW.winner
            AND a.batting_team<>b.batting_team AND a.runs<=b.runs)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Winner contradicts scores'; END IF;

IF NEW.winner IS NOT NULL THEN
        SET NEW.status='Completed';
    ELSEIF NEW.status='Completed' THEN
        SET NEW.status='Scheduled';
    END IF;
END$$

CREATE TRIGGER innings_side_insert BEFORE INSERT ON Innings FOR EACH ROW
BEGIN
    IF NEW.batting_team IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.batting_team IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER innings_side_update BEFORE UPDATE ON Innings FOR EACH ROW
BEGIN
    IF NEW.batting_team IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.batting_team IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER match_player_side_insert BEFORE INSERT ON Match_Player FOR EACH ROW
BEGIN
    IF NEW.team_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.team_id IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER match_player_side_update BEFORE UPDATE ON Match_Player FOR EACH ROW
BEGIN
    IF NEW.team_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.team_id IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER match_summary_side_insert BEFORE INSERT ON Match_Summary FOR EACH ROW
BEGIN
    IF EXISTS (
          SELECT 1 FROM Matches m JOIN Innings a ON m.match_id=a.match_id AND a.innings_no=1
          JOIN Innings b ON b.match_id=m.match_id AND b.innings_no=2
          WHERE m.match_id=NEW.match_id AND m.method IS NULL AND (
            (NEW.win_by_runs IS NOT NULL AND (m.winner<>a.batting_team OR NEW.win_by_runs<>a.runs-b.runs))
            OR (NEW.win_by_wickets IS NOT NULL AND (m.winner<>b.batting_team OR NEW.win_by_wickets<>10-b.wickets))
          )
       ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Margin contradicts scorecard'; END IF;
    IF (NEW.win_by_runs IS NOT NULL OR NEW.win_by_wickets IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND winner IS NOT NULL)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='A margin needs a winner'; END IF;
    IF NEW.toss_winner IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.toss_winner IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER match_summary_side_update BEFORE UPDATE ON Match_Summary FOR EACH ROW
BEGIN
    IF EXISTS (
          SELECT 1 FROM Matches m JOIN Innings a ON m.match_id=a.match_id AND a.innings_no=1
          JOIN Innings b ON b.match_id=m.match_id AND b.innings_no=2
          WHERE m.match_id=NEW.match_id AND m.method IS NULL AND (
            (NEW.win_by_runs IS NOT NULL AND (m.winner<>a.batting_team OR NEW.win_by_runs<>a.runs-b.runs))
            OR (NEW.win_by_wickets IS NOT NULL AND (m.winner<>b.batting_team OR NEW.win_by_wickets<>10-b.wickets))
          )
       ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Margin contradicts scorecard'; END IF;
    IF (NEW.win_by_runs IS NOT NULL OR NEW.win_by_wickets IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND winner IS NOT NULL)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='A margin needs a winner'; END IF;
    IF NEW.toss_winner IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.toss_winner IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER super_over_side_insert BEFORE INSERT ON Super_Over FOR EACH ROW
BEGIN
    IF NEW.batting_team IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.batting_team IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER super_over_side_update BEFORE UPDATE ON Super_Over FOR EACH ROW
BEGIN
    IF NEW.batting_team IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Matches WHERE match_id=NEW.match_id AND NEW.batting_team IN (team1,team2)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Team must be a match participant'; END IF;
END$$

CREATE TRIGGER keep_squad_history BEFORE DELETE ON Contract FOR EACH ROW
BEGIN
    IF EXISTS (SELECT 1 FROM Match_Player p JOIN Matches m USING(match_id)
               WHERE p.player_id=OLD.player_id AND m.season_no=OLD.season_no)
       OR EXISTS(SELECT 1 FROM Batting_Score b JOIN Innings i USING(innings_id)
                 WHERE b.player_id=OLD.player_id AND i.season_no=OLD.season_no)
       OR EXISTS(SELECT 1 FROM Bowling_Score b JOIN Innings i USING(innings_id)
                 WHERE b.player_id=OLD.player_id AND i.season_no=OLD.season_no)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Squad membership is linked to match records'; END IF;
END$$

CREATE TRIGGER batting_score_side_insert BEFORE INSERT ON Batting_Score FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM Innings i JOIN Matches m USING(match_id)
        JOIN Contract c ON c.season_no=m.season_no AND c.player_id=NEW.player_id
        WHERE i.innings_id=NEW.innings_id AND c.team_id=i.batting_team
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Select a player on the correct squad'; END IF;
END$$

CREATE TRIGGER batting_score_side_update BEFORE UPDATE ON Batting_Score FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM Innings i JOIN Matches m USING(match_id)
        JOIN Contract c ON c.season_no=m.season_no AND c.player_id=NEW.player_id
        WHERE i.innings_id=NEW.innings_id AND c.team_id=i.batting_team
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Select a player on the correct squad'; END IF;
END$$

CREATE TRIGGER bowling_score_side_insert BEFORE INSERT ON Bowling_Score FOR EACH ROW
BEGIN
    IF NEW.overs>4 AND NOT EXISTS (SELECT 1 FROM Innings WHERE innings_id=NEW.innings_id AND miscounted=1)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Over limit exceeded'; END IF;
IF NOT EXISTS (
        SELECT 1 FROM Innings i JOIN Matches m USING(match_id)
        JOIN Contract c ON c.season_no=m.season_no AND c.player_id=NEW.player_id
        WHERE i.innings_id=NEW.innings_id AND c.team_id=IF(m.team1=i.batting_team,m.team2,m.team1)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Select a player on the correct squad'; END IF;
END$$

CREATE TRIGGER bowling_score_side_update BEFORE UPDATE ON Bowling_Score FOR EACH ROW
BEGIN
    IF NEW.overs>4 AND NOT EXISTS (SELECT 1 FROM Innings WHERE innings_id=NEW.innings_id AND miscounted=1)
    THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Over limit exceeded'; END IF;
IF NOT EXISTS (
        SELECT 1 FROM Innings i JOIN Matches m USING(match_id)
        JOIN Contract c ON c.season_no=m.season_no AND c.player_id=NEW.player_id
        WHERE i.innings_id=NEW.innings_id AND c.team_id=IF(m.team1=i.batting_team,m.team2,m.team1)
    ) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Select a player on the correct squad'; END IF;
END$$


CREATE PROCEDURE finalize_season_winner(IN sn INT)
BEGIN
    UPDATE Season s LEFT JOIN Matches f ON f.final_season=s.season_no
    SET s.winner_team_id=f.winner,
        s.runner_up_id=IF(f.winner IS NULL,NULL,IF(f.winner=f.team1,f.team2,f.team1))
    WHERE s.season_no=sn;
END$$

-- Match triggers cannot re-read a mutating table. Use the new final result directly.
CREATE TRIGGER remember_final AFTER INSERT ON Matches FOR EACH ROW
BEGIN
    IF NEW.match_type='Final' AND NEW.winner IS NOT NULL THEN
        UPDATE Team SET trophies=COALESCE(trophies,0)+1 WHERE team_id=NEW.winner;
        UPDATE Season SET winner_team_id=NEW.winner,
            runner_up_id=IF(NEW.winner=NEW.team1,NEW.team2,NEW.team1) WHERE season_no=NEW.season_no;
    END IF;
END$$
CREATE TRIGGER revise_final AFTER UPDATE ON Matches FOR EACH ROW
BEGIN
    IF OLD.match_type='Final' THEN
        UPDATE Team SET trophies=GREATEST(0,COALESCE(trophies,0)-1) WHERE team_id=OLD.winner;
        UPDATE Season SET winner_team_id=NULL,runner_up_id=NULL WHERE season_no=OLD.season_no;
    END IF;
    IF NEW.match_type='Final' AND NEW.winner IS NOT NULL THEN
        UPDATE Team SET trophies=COALESCE(trophies,0)+1 WHERE team_id=NEW.winner;
        UPDATE Season SET winner_team_id=NEW.winner,
            runner_up_id=IF(NEW.winner=NEW.team1,NEW.team2,NEW.team1) WHERE season_no=NEW.season_no;
    END IF;
END$$
CREATE TRIGGER remove_final AFTER DELETE ON Matches FOR EACH ROW
BEGIN
    IF OLD.match_type='Final' THEN
        UPDATE Team SET trophies=GREATEST(0,COALESCE(trophies,0)-1) WHERE team_id=OLD.winner;
        UPDATE Season SET winner_team_id=NULL,runner_up_id=NULL WHERE season_no=OLD.season_no;
    END IF;
END$$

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


CREATE PROCEDURE GetTeamPlayers(IN t_id INT)
BEGIN
    SELECT DISTINCT p.player_id,p.name AS player_name
    FROM Player p JOIN Contract c USING(player_id) WHERE c.team_id=t_id ORDER BY player_name;
END$$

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
    LEFT JOIN Stadium     st  ON st.stadium_id = m.venue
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

-- One row per side per completed league fixture. No result is worth one point.
-- Net run rate uses full-length games only. Exclude revised targets rather than
-- approximating D/L par scores. Use the full quota when a side is all out.
CREATE VIEW v_league_sides AS
SELECT m.match_id,m.season_no,t.team_id,
       (m.winner <=> t.team_id) AS won,
       (m.status='No result') AS nr,
       IF(m.method IS NULL AND m.winner IS NOT NULL AND COALESCE(m.target_overs,20)=20
          AND a.overs>0 AND b.overs>0,1,0) AS rated,
       a.runs AS scored, b.runs AS conceded,
       IF(a.wickets=10,120,balls_in(a.overs)) AS faced,
       IF(b.wickets=10,120,balls_in(b.overs)) AS delivered
FROM Matches m
JOIN Team t ON t.team_id IN (m.team1,m.team2)
LEFT JOIN Innings a ON a.match_id=m.match_id AND a.batting_team=t.team_id
LEFT JOIN Innings b ON b.match_id=m.match_id AND b.batting_team<>t.team_id
WHERE m.match_type='League' AND m.status<>'Scheduled';

CREATE VIEW Points_Table AS
SELECT sides.team_id,sides.season_no,COUNT(g.match_id) AS matches_played,
       COALESCE(SUM(won),0) AS wins,COALESCE(SUM(1-won-nr),0) AS losses,
       COALESCE(SUM(nr),0) AS no_results,COALESCE(SUM(2*won+nr),0) AS points,
       COALESCE(SUM(rated),0) AS nrr_matches,
       ROUND(SUM(rated*scored)*6.000000/NULLIF(SUM(rated*faced),0)
            -SUM(rated*conceded)*6.000000/NULLIF(SUM(rated*delivered),0),3) AS nrr
FROM (
    SELECT season_no,team_id FROM Contract
    UNION SELECT season_no,team1 FROM Matches
    UNION SELECT season_no,team2 FROM Matches
) sides
LEFT JOIN v_league_sides g USING(season_no,team_id)
GROUP BY sides.team_id,sides.season_no;

CREATE VIEW v_points_table AS
SELECT t.name AS team_name,t.short_name,t.logo_url,pt.*
FROM Points_Table pt JOIN Team t USING(team_id);

CREATE VIEW v_batting_stats AS
SELECT p.player_id,p.name,p.nationality,p.profile_image,t.team_id,t.name AS team_name,
       t.short_name AS team_short_name,t.logo_url AS team_logo,i.season_no,
       COUNT(*) AS matches,SUM(b.runs) AS total_runs,MAX(b.runs) AS highest_score,
       SUM(b.fours) AS fours,SUM(b.sixes) AS sixes,SUM(b.balls) AS total_balls,
       SUM(b.is_out) AS outs,ROUND(SUM(b.runs)/NULLIF(SUM(b.is_out),0),2) AS batting_avg,
       calc_strike_rate(SUM(b.runs),SUM(b.balls)) AS strike_rate,
       SUM(b.runs BETWEEN 50 AND 99) AS fifties,SUM(b.runs>=100) AS hundreds
FROM Batting_Score b JOIN Innings i USING(innings_id)
JOIN Player p USING(player_id) JOIN Team t ON t.team_id=i.batting_team
GROUP BY p.player_id,t.team_id,i.season_no;

CREATE VIEW v_bowling_stats AS
SELECT p.player_id,p.name,p.nationality,p.profile_image,t.team_id,t.name AS team_name,
       t.short_name AS team_short_name,t.logo_url AS team_logo,i.season_no,
       COUNT(*) AS matches,SUM(b.wickets) AS total_wickets,
       SUM(balls_in(b.overs)) AS legal_balls,show_overs(SUM(balls_in(b.overs))) AS total_overs,
       SUM(b.runs_conceded) AS runs_conceded,
       calc_bowling_avg(SUM(b.runs_conceded),SUM(b.wickets)) AS bowling_avg,
       ROUND(SUM(b.runs_conceded)*6.0/NULLIF(SUM(balls_in(b.overs)),0),2) AS economy
FROM Bowling_Score b JOIN Innings i USING(innings_id)
JOIN Matches m ON m.match_id=i.match_id JOIN Player p ON p.player_id=b.player_id
JOIN Team t ON t.team_id=IF(i.batting_team=m.team1,m.team2,m.team1)
GROUP BY p.player_id,t.team_id,i.season_no;

-- Aggregate separately so a player's bowling spells never multiply batting rows.
CREATE VIEW Career_Statistics AS
WITH played AS (
    SELECT player_id, match_id FROM Match_Player
    UNION SELECT player_id,match_id FROM Batting_Score JOIN Innings USING(innings_id)
    UNION SELECT player_id,match_id FROM Bowling_Score JOIN Innings USING(innings_id)
), appearances AS (
    SELECT player_id,COUNT(*) AS n FROM played GROUP BY player_id
), bat AS (
    SELECT player_id,SUM(runs) AS runs,SUM(balls) AS balls,MAX(runs) AS highest,
           SUM(fours) AS fours,SUM(sixes) AS sixes,SUM(is_out) AS outs,
           SUM(runs BETWEEN 50 AND 99) AS fifties,SUM(runs>=100) AS hundreds
    FROM Batting_Score GROUP BY player_id
), bowl AS (
    SELECT player_id,SUM(wickets) AS wickets,SUM(balls_in(overs)) AS balls,
           SUM(runs_conceded) AS conceded,
           SUBSTRING_INDEX(GROUP_CONCAT(CONCAT(wickets,'/',runs_conceded)
             ORDER BY wickets DESC,runs_conceded ASC),',',1) AS best
    FROM Bowling_Score GROUP BY player_id
)
SELECT p.player_id,COALESCE(a.n,0) AS matches_played,COALESCE(b.runs,0) AS runs,
       COALESCE(b.balls,0) AS balls_faced,COALESCE(b.highest,0) AS highest_score,
       ROUND(b.runs/NULLIF(b.outs,0),2) AS batting_avg,calc_strike_rate(b.runs,b.balls) AS strike_rate,
       COALESCE(b.fifties,0) AS fifties,COALESCE(b.hundreds,0) AS hundreds,
       COALESCE(b.fours,0) AS fours,COALESCE(b.sixes,0) AS sixes,COALESCE(w.wickets,0) AS wickets,
       show_overs(COALESCE(w.balls,0)) AS overs_bowled,w.best AS best_figures,
       calc_bowling_avg(w.conceded,w.wickets) AS bowling_avg,
       ROUND(6.0*w.conceded/NULLIF(w.balls,0),2) AS economy
FROM Player p LEFT JOIN appearances a USING(player_id)
LEFT JOIN bat b USING(player_id) LEFT JOIN bowl w USING(player_id);

DELIMITER $$
CREATE FUNCTION calc_nrr(tid INT,sn INT) RETURNS DECIMAL(8,3) READS SQL DATA
RETURN (SELECT nrr FROM Points_Table WHERE team_id=tid AND season_no=sn)$$

-- Legacy callers can still request these statistics. Views always reflect current scores.
CREATE PROCEDURE update_nrr(IN sn INT)
BEGIN
    SELECT * FROM Points_Table WHERE season_no=sn ORDER BY points DESC,nrr DESC,team_id;
END$$
CREATE PROCEDURE update_career_stats(IN pid INT)
BEGIN
    SELECT * FROM Career_Statistics WHERE player_id=pid;
END$$
DELIMITER ;
CREATE VIEW v_match_schedule AS
SELECT m.match_id, m.season_no, s.year AS season_year,
    m.match_no, m.match_type, m.match_date, m.team1, m.team2, m.winner, m.status, m.method, m.target_runs, m.target_overs,
    t1.name AS team1_name, t1.short_name AS team1_short, t1.logo_url AS team1_logo,
    t2.name AS team2_name, t2.short_name AS team2_short, t2.logo_url AS team2_logo,
    tw.name AS winner_name, tw.short_name AS winner_short,
    st.name AS venue_name, st.city AS venue_city
FROM Matches m
JOIN Season      s   ON s.season_no   = m.season_no
JOIN Team        t1  ON t1.team_id    = m.team1
JOIN Team        t2  ON t2.team_id    = m.team2
LEFT JOIN Team   tw  ON tw.team_id    = m.winner
LEFT JOIN Stadium     st  ON st.stadium_id = m.venue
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

CREATE VIEW v_batting_milestones AS SELECT player_id, name AS player_name, nationality, profile_image, team_id, team_name, team_short_name, team_logo, season_no, fifties, hundreds, 10*fifties+20*hundreds AS milestone_points FROM v_batting_stats;
