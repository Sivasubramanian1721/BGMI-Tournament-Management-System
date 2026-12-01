-- ============================================================
-- BGMI Tournament Management System: schema
-- PostgreSQL
--
-- A database for running and analysing Battlegrounds Mobile India
-- (BGMI) esports tournaments: teams, players, their devices,
-- tournaments and stages, matches on different maps, and team and
-- player results. Leaderboards are calculated from match results
-- rather than stored, so standings can never disagree with the matches.
--
-- Inspired by: https://esports.battlegroundsmobileindia.com
-- ============================================================

DROP VIEW  IF EXISTS player_team_details;
DROP VIEW  IF EXISTS team_match_points;
DROP TABLE IF EXISTS Player_Match_Stats CASCADE;
DROP TABLE IF EXISTS Match_Result       CASCADE;
DROP TABLE IF EXISTS Match              CASCADE;
DROP TABLE IF EXISTS Placement_Points   CASCADE;
DROP TABLE IF EXISTS Stage              CASCADE;
DROP TABLE IF EXISTS Tournament         CASCADE;
DROP TABLE IF EXISTS Team_Player        CASCADE;
DROP TABLE IF EXISTS Player             CASCADE;
DROP TABLE IF EXISTS Team               CASCADE;
DROP TABLE IF EXISTS Map                CASCADE;
DROP TABLE IF EXISTS Device             CASCADE;

-- ------------------------------------------------------------
-- Reference tables
-- ------------------------------------------------------------
CREATE TABLE Device
(
    device_id    INTEGER,
    brand        TEXT    NOT NULL,
    model        TEXT    NOT NULL,
    refresh_rate INTEGER NOT NULL,
    CONSTRAINT device_pk         PRIMARY KEY (device_id),
    CONSTRAINT chk_refresh_rate  CHECK (refresh_rate >= 60)
);

CREATE TABLE Map
(
    map_id       INTEGER,
    map_name     TEXT NOT NULL UNIQUE,
    terrain_type TEXT NOT NULL,
    size         TEXT NOT NULL,
    CONSTRAINT map_pk   PRIMARY KEY (map_id),
    CONSTRAINT chk_size CHECK (size IN ('4x4', '6x6', '8x8'))
);

-- BGMI scoring rules: points awarded for each finishing position
CREATE TABLE Placement_Points
(
    placement INTEGER,
    points    INTEGER NOT NULL,
    CONSTRAINT placement_points_pk PRIMARY KEY (placement),
    CONSTRAINT chk_placement       CHECK (placement BETWEEN 1 AND 16),
    CONSTRAINT chk_points          CHECK (points >= 0)
);

-- ------------------------------------------------------------
-- Teams and players
-- ------------------------------------------------------------
CREATE TABLE Team
(
    team_id      INTEGER,
    team_name    TEXT    NOT NULL UNIQUE,
    region       TEXT    NOT NULL,
    coach_name   TEXT,
    founded_year INTEGER NOT NULL,
    CONSTRAINT team_pk          PRIMARY KEY (team_id),
    CONSTRAINT chk_region       CHECK (region IN ('North', 'South', 'East', 'West')),
    CONSTRAINT chk_founded_year CHECK (founded_year BETWEEN 2018 AND 2030)
);

CREATE TABLE Player
(
    player_id   INTEGER,
    player_name TEXT    NOT NULL,
    player_ign  TEXT    NOT NULL UNIQUE,   -- in-game name
    player_rank TEXT    NOT NULL,
    country     TEXT    NOT NULL DEFAULT 'India',
    player_dob  DATE,
    device_id   INTEGER NOT NULL,
    CONSTRAINT player_pk   PRIMARY KEY (player_id),
    CONSTRAINT player_device_fk FOREIGN KEY (device_id)
        REFERENCES Device (device_id) ON DELETE RESTRICT,
    CONSTRAINT chk_rank    CHECK (player_rank IN ('Conqueror', 'Ace Dominator', 'Ace Master', 'Ace', 'Crown')),
    CONSTRAINT chk_country CHECK (country = 'India')   -- BGMI is an India-only title
);

-- Many-to-many: players can move between teams over time
CREATE TABLE Team_Player
(
    player_id INTEGER NOT NULL,
    team_id   INTEGER NOT NULL,
    join_date DATE    NOT NULL,
    role      TEXT    NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT team_player_pk PRIMARY KEY (player_id, team_id),
    CONSTRAINT team_player_player_fk FOREIGN KEY (player_id)
        REFERENCES Player (player_id) ON DELETE CASCADE,
    CONSTRAINT team_player_team_fk FOREIGN KEY (team_id)
        REFERENCES Team (team_id) ON DELETE RESTRICT,
    CONSTRAINT chk_role CHECK (role IN ('IGL', 'ASSAULTER', 'ENTRY FRAGGER', 'SUPPORT'))
);

-- ------------------------------------------------------------
-- Tournaments, stages and matches
-- ------------------------------------------------------------
CREATE TABLE Tournament
(
    tournament_id   INTEGER,
    tournament_name TEXT    NOT NULL UNIQUE,
    start_date      DATE    NOT NULL,
    end_date        DATE    NOT NULL,
    location        TEXT,
    prize_pool_inr  INTEGER,
    CONSTRAINT tournament_pk  PRIMARY KEY (tournament_id),
    CONSTRAINT chk_tour_dates CHECK (end_date >= start_date),
    CONSTRAINT chk_prize_pool CHECK (prize_pool_inr > 0)
);

CREATE TABLE Stage
(
    stage_id      INTEGER,
    stage_name    TEXT    NOT NULL,
    start_date    DATE    NOT NULL,
    end_date      DATE    NOT NULL,
    tournament_id INTEGER NOT NULL,
    CONSTRAINT stage_pk            PRIMARY KEY (stage_id),
    CONSTRAINT stage_tournament_fk FOREIGN KEY (tournament_id)
        REFERENCES Tournament (tournament_id) ON DELETE CASCADE,
    CONSTRAINT chk_stage_dates     CHECK (end_date >= start_date)
);

-- A match belongs to one stage; its tournament is found through the stage
CREATE TABLE Match
(
    match_id     INTEGER,
    match_date   DATE    NOT NULL,
    duration_min INTEGER NOT NULL,
    stage_id     INTEGER NOT NULL,
    map_id       INTEGER NOT NULL,
    CONSTRAINT match_pk       PRIMARY KEY (match_id),
    CONSTRAINT match_stage_fk FOREIGN KEY (stage_id)
        REFERENCES Stage (stage_id) ON DELETE CASCADE,
    CONSTRAINT match_map_fk   FOREIGN KEY (map_id)
        REFERENCES Map (map_id) ON DELETE RESTRICT,
    CONSTRAINT chk_duration   CHECK (duration_min BETWEEN 10 AND 45)
);

-- Many-to-many: each match has up to 16 teams, each team plays many matches
CREATE TABLE Match_Result
(
    match_id  INTEGER NOT NULL,
    team_id   INTEGER NOT NULL,
    placement INTEGER NOT NULL,
    CONSTRAINT match_result_pk         PRIMARY KEY (match_id, team_id),
    CONSTRAINT match_result_unique_pos UNIQUE (match_id, placement),
    CONSTRAINT match_result_match_fk   FOREIGN KEY (match_id)
        REFERENCES Match (match_id) ON DELETE CASCADE,
    CONSTRAINT match_result_team_fk    FOREIGN KEY (team_id)
        REFERENCES Team (team_id) ON DELETE RESTRICT,
    CONSTRAINT match_result_points_fk  FOREIGN KEY (placement)
        REFERENCES Placement_Points (placement) ON DELETE RESTRICT
);

-- Individual player performance in each match
CREATE TABLE Player_Match_Stats
(
    match_id  INTEGER NOT NULL,
    player_id INTEGER NOT NULL,
    kills     INTEGER NOT NULL DEFAULT 0,
    damage    INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT player_match_stats_pk        PRIMARY KEY (match_id, player_id),
    CONSTRAINT player_match_stats_match_fk  FOREIGN KEY (match_id)
        REFERENCES Match (match_id) ON DELETE CASCADE,
    CONSTRAINT player_match_stats_player_fk FOREIGN KEY (player_id)
        REFERENCES Player (player_id) ON DELETE CASCADE,
    CONSTRAINT chk_kills  CHECK (kills BETWEEN 0 AND 40),
    CONSTRAINT chk_damage CHECK (damage >= 0)
);

-- ------------------------------------------------------------
-- Views
-- ------------------------------------------------------------

-- Team points for every match: placement points + 1 point per kill,
-- with team kills and damage summed from player stats
CREATE VIEW team_match_points AS
SELECT
    mr.match_id,
    m.match_date,
    s.stage_id,
    s.stage_name,
    s.tournament_id,
    m.map_id,
    mr.team_id,
    mr.placement,
    pp.points                       AS placement_points,
    COALESCE(SUM(pms.kills), 0)     AS kills,
    COALESCE(SUM(pms.damage), 0)    AS damage,
    pp.points + COALESCE(SUM(pms.kills), 0) AS total_points
FROM Match_Result mr
JOIN Match            m  ON m.match_id   = mr.match_id
JOIN Stage            s  ON s.stage_id   = m.stage_id
JOIN Placement_Points pp ON pp.placement = mr.placement
LEFT JOIN Team_Player tp ON tp.team_id   = mr.team_id
LEFT JOIN Player_Match_Stats pms
       ON pms.match_id = mr.match_id AND pms.player_id = tp.player_id
GROUP BY mr.match_id, m.match_date, s.stage_id, s.stage_name, s.tournament_id,
         m.map_id, mr.team_id, mr.placement, pp.points;

-- Player roster with team and role
CREATE VIEW player_team_details AS
SELECT
    p.player_id,
    p.player_name,
    p.player_ign,
    t.team_id,
    t.team_name,
    tp.role
FROM Player p
JOIN Team_Player tp ON tp.player_id = p.player_id
JOIN Team        t  ON t.team_id    = tp.team_id
WHERE tp.is_active;
