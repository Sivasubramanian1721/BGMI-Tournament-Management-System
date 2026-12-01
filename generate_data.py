"""
Generates sample_data.sql: a realistic sample dataset for the
BGMI Tournament Management database (run schema.sql first).

Run:  python generate_data.py
The output is fully reproducible (fixed random seed).
"""
import random
from datetime import date, timedelta

random.seed(42)
OUT = "sample_data.sql"

# ---------------------------------------------------------------- reference data
devices = [
    (101, "Apple", "iPhone 14 Pro", 120), (102, "Asus", "ROG Phone 6", 165),
    (103, "Samsung", "Galaxy S23 Ultra", 120), (104, "OnePlus", "OnePlus 11", 120),
    (105, "Xiaomi", "Black Shark 5", 144), (106, "Poco", "Poco F4 GT", 120),
    (107, "iQOO", "iQOO 11", 144), (108, "Motorola", "Edge 30", 144),
    (109, "Realme", "Realme GT Neo 3", 120), (110, "Vivo", "Vivo X90", 120),
    (111, "Nothing", "Phone (2)", 120), (112, "Google", "Pixel 8", 90),  # 112 unused: shows 0:M
]

maps = [(601, "Erangel", "Grassland", "8x8"), (602, "Miramar", "Desert", "8x8"),
        (603, "Sanhok", "Forest", "4x4"), (604, "Vikendi", "Snow", "6x6")]

# team_id, name, region, coach, founded, strength (hidden: drives results, not stored)
teams = [
    (301, "Team Xtreme", "South", "Arvind Rao", 2021, 0.80),
    (302, "Alpha Squad", "North", "Manish Gupta", 2020, 0.70),
    (303, "Blaze Esports", "West", "Rohan Mehta", 2022, 0.90),
    (304, "Nova Titans", "East", "Sourav Ghosh", 2021, 0.55),
    (305, "Phoenix Army", "South", "Kiran Nair", 2020, 0.95),
    (306, "Shadow Hunters", "North", "Deepak Yadav", 2022, 0.60),
    (307, "Infinity Rage", "West", "Nikhil Desai", 2023, 0.45),
    (308, "Valiant Wolves", "East", "Abhijit Sen", 2023, 0.50),
    (309, "Nemesis Force", "South", "Suresh Pillai", 2021, 0.65),
    (310, "Echo Strike", "North", "Gaurav Chauhan", 2022, 0.40),
    (311, "Crimson Vipers", "West", "Harsh Shah", 2023, 0.75),
    (312, "Storm Riders", "East", "Pritam Bose", 2022, 0.35),
    (313, "Iron Legion", "South", "Venkat Iyer", 2020, 0.60),
    (314, "Rogue Raptors", "North", "Ankit Verma", 2023, 0.30),
    (315, "Titan Fury", "West", "Sameer Joshi", 2021, 0.50),
    (316, "Lunar Knights", "East", "Rahul Das", 2022, 0.45),
]

first = ["Arjun", "Neha", "Ravi", "Sneha", "Karan", "Priya", "Anil", "Ritika", "Vikram", "Maya",
         "Aditya", "Pooja", "Rahul", "Ishaan", "Kavya", "Siddharth", "Ananya", "Rohit", "Meera", "Varun",
         "Tanvi", "Aman", "Divya", "Harsh", "Nisha", "Yash", "Shreya", "Kunal", "Aisha", "Dev",
         "Ira", "Manav"]
last = ["Reddy", "Sharma", "Kumar", "Roy", "Patel", "Das", "Singh", "Joshi", "Bhat", "Iyer",
        "Nair", "Mehta", "Gupta", "Verma", "Rao", "Shah"]
ign_words = ["Viper", "Ghost", "Blaze", "Hawk", "Storm", "Frost", "Rage", "Ace", "Bolt", "Shadow",
             "Titan", "Fury", "Nova", "Raptor", "Wolf", "Cobra"]
ranks = ["Conqueror", "Ace Dominator", "Ace Master", "Ace", "Crown"]
roles = ["IGL", "ASSAULTER", "ENTRY FRAGGER", "SUPPORT"]
# relative kill tendency by role
role_kill = {"IGL": 0.8, "ASSAULTER": 1.3, "ENTRY FRAGGER": 1.2, "SUPPORT": 0.7}

players, team_players = [], []
used_names, used_igns = set(), set()
pid = 201
for t in teams:
    for role in roles:
        while True:
            name = f"{random.choice(first)} {random.choice(last)}"
            if name not in used_names:
                break
        while True:
            ign = f"{t[1].split()[0][:4].upper()}{random.choice(ign_words)}"
            if ign not in used_igns:
                break
        used_names.add(name); used_igns.add(ign)
        dob = date(1997, 1, 1) + timedelta(days=random.randint(0, 2900))
        dev = random.choice([d[0] for d in devices[:-1]])
        skill = round(random.uniform(0.8, 1.2), 2)  # hidden
        players.append((pid, name, ign, random.choice(ranks), "India", dob, dev, t[0], role, skill))
        team_players.append((pid, t[0], date(2024, random.randint(1, 12), random.randint(1, 28)), role))
        pid += 1

tournaments = [
    (401, "BGIS 2025", date(2025, 1, 15), date(2025, 4, 15), "Hyderabad", 20000000),
    (402, "BGMI Masters Series 2025", date(2025, 6, 1), date(2025, 8, 30), "Mumbai", 10000000),
    (403, "BGMI Pro Series 2025", date(2025, 9, 1), date(2025, 12, 1), "Bengaluru", 7000000),
]
stages = [
    (501, "League Stage", date(2025, 1, 15), date(2025, 2, 15), 401),
    (502, "Semi Finals", date(2025, 3, 1), date(2025, 3, 31), 401),
    (503, "Grand Finals", date(2025, 4, 1), date(2025, 4, 15), 401),
    (504, "League Stage", date(2025, 6, 1), date(2025, 7, 1), 402),
    (505, "Grand Finals", date(2025, 8, 1), date(2025, 8, 30), 402),
    (506, "League Stage", date(2025, 9, 1), date(2025, 10, 15), 403),
    (507, "Grand Finals", date(2025, 11, 1), date(2025, 12, 1), 403),
]
# BGMI-style scoring: placement points + 1 point per kill
placement_points = [(1, 10), (2, 6), (3, 5), (4, 4), (5, 3), (6, 2), (7, 1), (8, 1)] + \
                   [(p, 0) for p in range(9, 17)]

# ---------------------------------------------------------------- matches and results
matches, results, pstats = [], [], []
mid = 701
for st in stages:
    for i in range(4):  # 4 matches per stage, rotating maps
        mdate = st[2] + timedelta(days=i * 2)
        mp = maps[i % len(maps)][0]
        matches.append((mid, mdate, random.randint(26, 34), st[0], mp))
        # placement: team strength + noise
        perf = sorted(teams, key=lambda t: t[5] + random.gauss(0, 0.25), reverse=True)
        weights = {}
        for place, t in enumerate(perf, start=1):
            results.append((mid, t[0], place))
            survive = (17 - place) / 16
            for p in [p for p in players if p[7] == t[0]]:
                weights[p[0]] = t[5] * role_kill[p[8]] * p[9] * (0.3 + survive) ** 1.5
        # a 64-player lobby can have at most 63 kills; share a realistic total out by weight
        total_kills = random.randint(48, 60)
        kills = dict.fromkeys(weights, 0)
        for k in random.choices(list(weights), weights=list(weights.values()), k=total_kills):
            kills[k] += 1
        for pid_, k in kills.items():
            damage = int(k * random.uniform(95, 125) + random.uniform(40, 260))
            pstats.append((mid, pid_, k, damage))
        mid += 1

# ---------------------------------------------------------------- write SQL
def q(v):
    if v is None:
        return "NULL"
    if isinstance(v, (int, float)):
        return str(v)
    if isinstance(v, date):
        return f"'{v.isoformat()}'"
    return "'" + str(v).replace("'", "''") + "'"

def insert(table, cols, rows):
    body = ",\n".join("(" + ", ".join(q(v) for v in r) + ")" for r in rows)
    return f"INSERT INTO {table} ({', '.join(cols)}) VALUES\n{body};\n\n"

with open(OUT, "w", encoding="utf-8") as f:
    f.write("-- BGMI Tournament Management System: sample data\n"
            "-- Generated by generate_data.py (fixed seed, fictional players and teams).\n"
            "-- Run schema.sql first.\n\n")
    f.write(insert("Device", ["device_id", "brand", "model", "refresh_rate"], devices))
    f.write(insert("Map", ["map_id", "map_name", "terrain_type", "size"], maps))
    f.write(insert("Team", ["team_id", "team_name", "region", "coach_name", "founded_year"],
                   [t[:5] for t in teams]))
    f.write(insert("Player", ["player_id", "player_name", "player_ign", "player_rank", "country", "player_dob", "device_id"],
                   [p[:7] for p in players]))
    f.write(insert("Team_Player", ["player_id", "team_id", "join_date", "role"], team_players))
    f.write(insert("Tournament", ["tournament_id", "tournament_name", "start_date", "end_date", "location", "prize_pool_inr"], tournaments))
    f.write(insert("Stage", ["stage_id", "stage_name", "start_date", "end_date", "tournament_id"], stages))
    f.write(insert("Placement_Points", ["placement", "points"], placement_points))
    f.write(insert("Match", ["match_id", "match_date", "duration_min", "stage_id", "map_id"], matches))
    f.write(insert("Match_Result", ["match_id", "team_id", "placement"], results))
    f.write(insert("Player_Match_Stats", ["match_id", "player_id", "kills", "damage"], pstats))

print(f"Wrote {OUT}: {len(teams)} teams, {len(players)} players, {len(matches)} matches, "
      f"{len(results)} team results, {len(pstats)} player stat rows")
