-- ============================================================
-- BGMI Tournament Management System: analysis queries
-- Run schema.sql and sample_data.sql first.
-- ============================================================

-- Q1. Who won BGIS 2025?
-- Overall leaderboard. Ties are broken the BGMI way:
-- match wins first, then placement points, then kills.
SELECT
    RANK() OVER (ORDER BY SUM(tmp.total_points) DESC,
                          COUNT(*) FILTER (WHERE tmp.placement = 1) DESC,
                          SUM(tmp.placement_points) DESC,
                          SUM(tmp.kills) DESC) AS rank,
    t.team_name,
    SUM(tmp.total_points)                       AS total_points,
    SUM(tmp.placement_points)                   AS placement_points,
    SUM(tmp.kills)                              AS kills,
    COUNT(*) FILTER (WHERE tmp.placement = 1)   AS match_wins
FROM team_match_points tmp
JOIN Team       t  ON t.team_id        = tmp.team_id
JOIN Tournament tr ON tr.tournament_id = tmp.tournament_id
WHERE tr.tournament_name = 'BGIS 2025'
GROUP BY t.team_name
ORDER BY rank
LIMIT 8;

-- Q2. Do teams win through fighting or through survival?
-- Share of each team's points that came from kills, across all tournaments.
SELECT
    t.team_name,
    SUM(tmp.total_points) AS total_points,
    ROUND(100.0 * SUM(tmp.kills) / NULLIF(SUM(tmp.total_points), 0), 1) AS pct_points_from_kills,
    CASE
        WHEN 1.0 * SUM(tmp.kills) / NULLIF(SUM(tmp.total_points), 0) >= 0.65 THEN 'Aggressive'
        WHEN 1.0 * SUM(tmp.kills) / NULLIF(SUM(tmp.total_points), 0) >= 0.55 THEN 'Balanced'
        ELSE 'Placement-focused'
    END AS play_style
FROM team_match_points tmp
JOIN Team t ON t.team_id = tmp.team_id
GROUP BY t.team_name
HAVING SUM(tmp.total_points) >= 150
ORDER BY total_points DESC;

-- Q3. Who are the top fraggers (MVP candidates) of the season?
SELECT
    RANK() OVER (ORDER BY SUM(pms.kills) DESC)  AS rank,
    ptd.player_ign,
    ptd.team_name,
    ptd.role,
    SUM(pms.kills)                              AS kills,
    ROUND(AVG(pms.kills), 2)                    AS kills_per_match,
    ROUND(AVG(pms.damage))                      AS avg_damage
FROM Player_Match_Stats pms
JOIN player_team_details ptd ON ptd.player_id = pms.player_id
GROUP BY ptd.player_ign, ptd.team_name, ptd.role
ORDER BY rank
LIMIT 10;

-- Q4. Which players carry their team?
-- Each player's share of their team's total kills (window function over the team).
WITH player_kills AS (
    SELECT
        ptd.team_name,
        ptd.player_ign,
        ptd.role,
        SUM(pms.kills) AS kills
    FROM Player_Match_Stats pms
    JOIN player_team_details ptd ON ptd.player_id = pms.player_id
    GROUP BY ptd.team_name, ptd.player_ign, ptd.role
)
SELECT
    team_name,
    player_ign,
    role,
    kills,
    ROUND(100.0 * kills / SUM(kills) OVER (PARTITION BY team_name), 1) AS pct_of_team_kills
FROM player_kills
WHERE team_name IN ('Blaze Esports', 'Phoenix Army', 'Team Xtreme')
ORDER BY team_name, kills DESC;

-- Q5. How does each role contribute?
SELECT
    tp.role,
    COUNT(DISTINCT tp.player_id)        AS players,
    ROUND(AVG(pms.kills), 2)            AS avg_kills_per_match,
    ROUND(AVG(pms.damage))              AS avg_damage_per_match
FROM Player_Match_Stats pms
JOIN Team_Player tp ON tp.player_id = pms.player_id
GROUP BY tp.role
ORDER BY avg_kills_per_match DESC;

-- Q6. What is each top team's best map?
-- Average placement by map, keeping each team's best map with ROW_NUMBER().
WITH map_perf AS (
    SELECT
        t.team_name,
        mp.map_name,
        COUNT(*)                        AS matches,
        ROUND(AVG(tmp.placement), 1)    AS avg_placement,
        ROUND(AVG(tmp.total_points), 1) AS avg_points
    FROM team_match_points tmp
    JOIN Team t  ON t.team_id = tmp.team_id
    JOIN Map  mp ON mp.map_id = tmp.map_id
    GROUP BY t.team_name, mp.map_name
),
ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY team_name ORDER BY avg_points DESC) AS rn
    FROM map_perf
)
SELECT team_name, map_name AS best_map, matches, avg_placement, avg_points
FROM ranked
WHERE rn = 1
  AND team_name IN (SELECT t.team_name
                    FROM team_match_points tmp JOIN Team t ON t.team_id = tmp.team_id
                    GROUP BY t.team_name
                    ORDER BY SUM(tmp.total_points) DESC
                    LIMIT 6)
ORDER BY avg_points DESC;

-- Q7. Which teams are the most consistent?
-- Average and standard deviation of placement across every match.
SELECT
    t.team_name,
    COUNT(*)                                      AS matches,
    ROUND(AVG(tmp.placement), 1)                  AS avg_placement,
    ROUND(STDDEV(tmp.placement), 1)               AS placement_std_dev,
    COUNT(*) FILTER (WHERE tmp.placement <= 4)    AS top4_finishes
FROM team_match_points tmp
JOIN Team t ON t.team_id = tmp.team_id
GROUP BY t.team_name
ORDER BY avg_placement
LIMIT 8;

-- Q8. How did the BGIS 2025 title race unfold?
-- Running total of points match by match for the top 3 teams.
WITH bgis AS (
    SELECT tmp.*, t.team_name
    FROM team_match_points tmp
    JOIN Team       t  ON t.team_id        = tmp.team_id
    JOIN Tournament tr ON tr.tournament_id = tmp.tournament_id
    WHERE tr.tournament_name = 'BGIS 2025'
),
top3 AS (
    SELECT team_id FROM bgis GROUP BY team_id ORDER BY SUM(total_points) DESC LIMIT 3
)
SELECT
    b.match_id,
    b.stage_name,
    b.team_name,
    b.total_points AS match_points,
    SUM(b.total_points) OVER (PARTITION BY b.team_id ORDER BY b.match_date, b.match_id) AS running_total
FROM bgis b
WHERE b.team_id IN (SELECT team_id FROM top3)
ORDER BY b.match_id, running_total DESC;

-- Q9. Which teams improved most from the league stage to the finals?
-- Average points per match by stage, compared with LAG().
WITH stage_avg AS (
    SELECT
        tr.tournament_name,
        tmp.stage_id,
        tmp.stage_name,
        t.team_name,
        ROUND(AVG(tmp.total_points), 1) AS avg_points
    FROM team_match_points tmp
    JOIN Team       t  ON t.team_id        = tmp.team_id
    JOIN Tournament tr ON tr.tournament_id = tmp.tournament_id
    WHERE tr.tournament_name = 'BGMI Pro Series 2025'
    GROUP BY tr.tournament_name, tmp.stage_id, tmp.stage_name, t.team_name
)
SELECT
    team_name,
    LAG(avg_points) OVER (PARTITION BY team_name ORDER BY stage_id) AS league_avg_points,
    avg_points                                                       AS finals_avg_points,
    avg_points - LAG(avg_points) OVER (PARTITION BY team_name ORDER BY stage_id) AS change
FROM stage_avg
ORDER BY change DESC NULLS LAST
LIMIT 5;

-- Q10. Does a higher refresh-rate device go with more kills?
SELECT
    d.refresh_rate,
    COUNT(DISTINCT p.player_id)     AS players,
    ROUND(AVG(pms.kills), 2)        AS avg_kills_per_match
FROM Player_Match_Stats pms
JOIN Player p ON p.player_id = pms.player_id
JOIN Device d ON d.device_id = p.device_id
GROUP BY d.refresh_rate
ORDER BY d.refresh_rate;

-- Q11. Data quality check: every match should have exactly 16 teams,
-- and no more than 63 kills (the maximum in a 64-player lobby).
-- An empty result means the data passes.
WITH team_counts AS (
    SELECT match_id, COUNT(*) AS teams
    FROM Match_Result
    GROUP BY match_id
),
kill_counts AS (
    SELECT match_id, SUM(kills) AS total_kills
    FROM Player_Match_Stats
    GROUP BY match_id
)
SELECT m.match_id, tc.teams, kc.total_kills
FROM Match m
LEFT JOIN team_counts tc ON tc.match_id = m.match_id
LEFT JOIN kill_counts kc ON kc.match_id = m.match_id
WHERE COALESCE(tc.teams, 0) <> 16
   OR COALESCE(kc.total_kills, 0) > 63;
