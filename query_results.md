# Query results
Output of every query in `analysis_queries.sql`, run on PostgreSQL 16 against `sample_data.sql`.

## Q1. Who won BGIS 2025?
Overall leaderboard. Ties are broken the BGMI way: match wins first, then placement points, then kills.

```sql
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
```

| rank | team_name | total_points | placement_points | kills | match_wins |
|---|---|---|---|---|---|
| 1 | Phoenix Army | 162 | 69 | 93 | 4 |
| 2 | Blaze Esports | 162 | 66 | 96 | 3 |
| 3 | Team Xtreme | 124 | 55 | 69 | 1 |
| 4 | Crimson Vipers | 80 | 31 | 49 | 0 |
| 5 | Nemesis Force | 74 | 25 | 49 | 0 |
| 6 | Alpha Squad | 70 | 24 | 46 | 0 |
| 7 | Shadow Hunters | 63 | 18 | 45 | 0 |
| 8 | Nova Titans | 58 | 17 | 41 | 1 |

## Q2. Do teams win through fighting or through survival?
Share of each team's points that came from kills, across all tournaments.

```sql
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
```

| team_name | total_points | pct_points_from_kills | play_style |
|---|---|---|---|
| Phoenix Army | 381 | 57.0 | Balanced |
| Blaze Esports | 373 | 61.9 | Balanced |
| Team Xtreme | 287 | 54.7 | Placement-focused |
| Crimson Vipers | 218 | 61.9 | Balanced |
| Alpha Squad | 185 | 67.6 | Aggressive |

## Q3. Who are the top fraggers (MVP candidates) of the season?

```sql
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
```

| rank | player_ign | team_name | role | kills | kills_per_match | avg_damage |
|---|---|---|---|---|---|---|
| 1 | PHOEBlaze | Phoenix Army | ASSAULTER | 76 | 2.71 | 449 |
| 2 | BLAZAce | Blaze Esports | ASSAULTER | 74 | 2.64 | 434 |
| 3 | PHOEBolt | Phoenix Army | ENTRY FRAGGER | 68 | 2.43 | 412 |
| 4 | BLAZCobra | Blaze Esports | ENTRY FRAGGER | 63 | 2.25 | 401 |
| 5 | TEAMGhost | Team Xtreme | ASSAULTER | 53 | 1.89 | 363 |
| 6 | TEAMAce | Team Xtreme | ENTRY FRAGGER | 52 | 1.86 | 364 |
| 7 | BLAZWolf | Blaze Esports | IGL | 49 | 1.75 | 345 |
| 8 | CRIMAce | Crimson Vipers | ENTRY FRAGGER | 48 | 1.71 | 328 |
| 9 | BLAZNova | Blaze Esports | SUPPORT | 45 | 1.61 | 323 |
| 10 | PHOETitan | Phoenix Army | IGL | 44 | 1.57 | 328 |

## Q4. Which players carry their team?
Each player's share of their team's total kills (window function over the team).

```sql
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
```

| team_name | player_ign | role | kills | pct_of_team_kills |
|---|---|---|---|---|
| Blaze Esports | BLAZAce | ASSAULTER | 74 | 32.0 |
| Blaze Esports | BLAZCobra | ENTRY FRAGGER | 63 | 27.3 |
| Blaze Esports | BLAZWolf | IGL | 49 | 21.2 |
| Blaze Esports | BLAZNova | SUPPORT | 45 | 19.5 |
| Phoenix Army | PHOEBlaze | ASSAULTER | 76 | 35.0 |
| Phoenix Army | PHOEBolt | ENTRY FRAGGER | 68 | 31.3 |
| Phoenix Army | PHOETitan | IGL | 44 | 20.3 |
| Phoenix Army | PHOENova | SUPPORT | 29 | 13.4 |
| Team Xtreme | TEAMGhost | ASSAULTER | 53 | 33.8 |
| Team Xtreme | TEAMAce | ENTRY FRAGGER | 52 | 33.1 |
| Team Xtreme | TEAMStorm | SUPPORT | 29 | 18.5 |
| Team Xtreme | TEAMBolt | IGL | 23 | 14.6 |

## Q5. How does each role contribute?

```sql
SELECT
    tp.role,
    COUNT(DISTINCT tp.player_id)        AS players,
    ROUND(AVG(pms.kills), 2)            AS avg_kills_per_match,
    ROUND(AVG(pms.damage))              AS avg_damage_per_match
FROM Player_Match_Stats pms
JOIN Team_Player tp ON tp.player_id = pms.player_id
GROUP BY tp.role
ORDER BY avg_kills_per_match DESC;
```

| role | players | avg_kills_per_match | avg_damage_per_match |
|---|---|---|---|
| ASSAULTER | 16 | 1.09 | 270 |
| ENTRY FRAGGER | 16 | 1.01 | 261 |
| IGL | 16 | 0.70 | 222 |
| SUPPORT | 16 | 0.59 | 215 |

## Q6. What is each top team's best map?
Average placement by map, keeping each team's best map with ROW_NUMBER().

```sql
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
```

| team_name | best_map | matches | avg_placement | avg_points |
|---|---|---|---|---|
| Blaze Esports | Vikendi | 7 | 2.6 | 15.9 |
| Phoenix Army | Sanhok | 7 | 3.1 | 14.4 |
| Team Xtreme | Miramar | 7 | 3.3 | 11.4 |
| Crimson Vipers | Sanhok | 7 | 6.4 | 9.1 |
| Alpha Squad | Sanhok | 7 | 6.6 | 7.4 |
| Shadow Hunters | Sanhok | 7 | 5.9 | 5.9 |

## Q7. Which teams are the most consistent?
Average and standard deviation of placement across every match.

```sql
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
```

| team_name | matches | avg_placement | placement_std_dev | top4_finishes |
|---|---|---|---|---|
| Phoenix Army | 28 | 3.1 | 2.3 | 21 |
| Blaze Esports | 28 | 3.8 | 2.5 | 16 |
| Team Xtreme | 28 | 4.1 | 3.4 | 18 |
| Crimson Vipers | 28 | 6.6 | 4.3 | 10 |
| Alpha Squad | 28 | 6.8 | 3.4 | 8 |
| Shadow Hunters | 28 | 7.7 | 3.5 | 8 |
| Nemesis Force | 28 | 8.0 | 3.3 | 5 |
| Iron Legion | 28 | 8.1 | 4.4 | 8 |

## Q8. How did the BGIS 2025 title race unfold?
Running total of points match by match for the top 3 teams.

```sql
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
```

| match_id | stage_name | team_name | match_points | running_total |
|---|---|---|---|---|
| 701 | League Stage | Team Xtreme | 17 | 17 |
| 701 | League Stage | Blaze Esports | 15 | 15 |
| 701 | League Stage | Phoenix Army | 11 | 11 |
| 702 | League Stage | Team Xtreme | 10 | 27 |
| 702 | League Stage | Phoenix Army | 14 | 25 |
| 702 | League Stage | Blaze Esports | 6 | 21 |
| 703 | League Stage | Team Xtreme | 14 | 41 |
| 703 | League Stage | Blaze Esports | 19 | 40 |
| 703 | League Stage | Phoenix Army | 6 | 31 |
| 704 | League Stage | Blaze Esports | 22 | 62 |
| 704 | League Stage | Team Xtreme | 15 | 56 |
| 704 | League Stage | Phoenix Army | 11 | 42 |
| 705 | Semi Finals | Blaze Esports | 14 | 76 |
| 705 | Semi Finals | Team Xtreme | 12 | 68 |
| 705 | Semi Finals | Phoenix Army | 17 | 59 |
| 706 | Semi Finals | Blaze Esports | 5 | 81 |
| 706 | Semi Finals | Team Xtreme | 11 | 79 |
| 706 | Semi Finals | Phoenix Army | 12 | 71 |
| 707 | Semi Finals | Blaze Esports | 14 | 95 |
| 707 | Semi Finals | Phoenix Army | 18 | 89 |
| 707 | Semi Finals | Team Xtreme | 7 | 86 |
| 708 | Semi Finals | Blaze Esports | 19 | 114 |
| 708 | Semi Finals | Phoenix Army | 11 | 100 |
| 708 | Semi Finals | Team Xtreme | 10 | 96 |
| 709 | Grand Finals | Blaze Esports | 10 | 124 |
| 709 | Grand Finals | Phoenix Army | 9 | 109 |
| 709 | Grand Finals | Team Xtreme | 1 | 97 |
| 710 | Grand Finals | Blaze Esports | 13 | 137 |
| 710 | Grand Finals | Phoenix Army | 17 | 126 |
| 710 | Grand Finals | Team Xtreme | 9 | 106 |
| 711 | Grand Finals | Blaze Esports | 11 | 148 |
| 711 | Grand Finals | Phoenix Army | 20 | 146 |
| 711 | Grand Finals | Team Xtreme | 14 | 120 |
| 712 | Grand Finals | Blaze Esports | 14 | 162 |
| 712 | Grand Finals | Phoenix Army | 16 | 162 |
| 712 | Grand Finals | Team Xtreme | 4 | 124 |

## Q9. Which teams improved most from the league stage to the finals?
Average points per match by stage, compared with LAG().

```sql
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
```

| team_name | league_avg_points | finals_avg_points | change |
|---|---|---|---|
| Iron Legion | 3.8 | 10.5 | 6.7 |
| Team Xtreme | 7.3 | 13.5 | 6.2 |
| Titan Fury | 0.8 | 4.0 | 3.2 |
| Rogue Raptors | 0.3 | 2.0 | 1.7 |
| Infinity Rage | 1.8 | 3.0 | 1.2 |

## Q10. Does a higher refresh-rate device go with more kills?

```sql
SELECT
    d.refresh_rate,
    COUNT(DISTINCT p.player_id)     AS players,
    ROUND(AVG(pms.kills), 2)        AS avg_kills_per_match
FROM Player_Match_Stats pms
JOIN Player p ON p.player_id = pms.player_id
JOIN Device d ON d.device_id = p.device_id
GROUP BY d.refresh_rate
ORDER BY d.refresh_rate;
```

| refresh_rate | players | avg_kills_per_match |
|---|---|---|
| 120 | 45 | 0.79 |
| 144 | 11 | 1.07 |
| 165 | 8 | 0.84 |

## Q11. Data quality check: every match should have exactly 16 teams,
and no more than 63 kills (the maximum in a 64-player lobby). An empty result means the data passes.

```sql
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
```

*No rows returned: every match passes the check.*
