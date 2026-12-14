"""Build a server-side catalog and building lookup from the two public CSVs."""
import argparse
import csv
import hashlib
import re
import sqlite3
import statistics
from collections import defaultdict
from pathlib import Path

ROAD = re.compile(r"^대전(?:광역시)?\s*(동구|중구|서구|대덕구|유성구)\s+([^\s,(]+?(?:로|길))\s*(지하)?\s*(\d+(?:-\d+)?)(?=$|[\s,(])")
GROUPS = {
    "카페·빵집": "커피 제과 아이스크림",
    "음식점": "음식점 치킨 중식 일식 서양식 패스트푸드 뷔페 주점",
    "편의점·마트": "편의점 슈퍼마켓 대형할인점 대형_할인점",
    "약국": "약국 한약방",
    "병원": "내과 병원 의원 치과 외과 안과 소아과 산부인과 이비인후과 피부과 신경정신과",
    "교육": "학원 교습 학교 유치원 교육",
    "미용": "미용실 이발소 체형미",
    "주유소": "주유소",
    "충전소": "충전소",
}
def category(industry):
    for group, patterns in GROUPS.items():
        if any(p.replace("_", " ") in industry for p in patterns.split()):
            return group
    return "기타"

def building(address):
    match = ROAD.match(address.strip())
    return match.groups() if match else None

def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as source:
        yield from csv.DictReader(source)

def build(merchants, stores, output):
    coordinates = defaultdict(set)
    neighborhoods = defaultdict(set)
    for row in read_csv(stores):
        key = building(row["도로명주소"])
        if not key:
            continue
        try:
            point = (float(row["위도"]), float(row["경도"]))
        except ValueError:
            continue
        if not (36.1 < point[0] < 36.52 and 127.2 < point[1] < 127.58):
            continue
        coordinates[key].add(point)
        for col in ("행정동명", "법정동명"):
            if row[col]:
                neighborhoods[row["시군구명"], row[col]].add(point)

    output.parent.mkdir(parents=True, exist_ok=True)
    stage = output.with_suffix(".tmp")
    with sqlite3.connect(stage) as db:
        db.executescript("""
            DROP TABLE IF EXISTS merchant;
            DROP TABLE IF EXISTS place;
            DROP TABLE IF EXISTS building;
            CREATE TABLE building(key TEXT PRIMARY KEY, lat REAL, lon REAL);
            CREATE TABLE merchant(id TEXT PRIMARY KEY, name TEXT, address TEXT,
                industry TEXT, category TEXT, lat REAL, lon REAL);
            CREATE TABLE place(name TEXT, detail TEXT, lat REAL, lon REAL);
        """)
        buildings = {}
        for key, pts in coordinates.items():
            lats, lons = zip(*pts)
            if max(lats) - min(lats) <= .0004 and max(lons) - min(lons) <= .0005:
                buildings[key] = round(statistics.median(lats), 6), round(statistics.median(lons), 6)
                db.execute("INSERT INTO building VALUES (?,?,?)", ("|".join(v or "" for v in key), *buildings[key]))
        raw = 0
        for row in read_csv(merchants):
            raw += 1
            name, address, industry = (" ".join(row[col].split()) for col in ("가맹점명", "주소", "업종명"))
            identity = hashlib.sha256((name + "\0" + address + "\0" + industry).encode()).hexdigest()[:24]
            lat, lon = buildings.get(building(address), (None, None))
            db.execute("INSERT OR IGNORE INTO merchant VALUES (?,?,?,?,?,?,?)",
                       (identity, name, address, industry, category(industry), lat, lon))
        for (district, name), points in sorted(neighborhoods.items()):
            lats, lons = zip(*points)
            db.execute("INSERT INTO place VALUES (?,?,?,?)", (name, district + " · 동네 중심", statistics.median(lats), statistics.median(lons)))
        # Daejeon Transportation Corporation published above-ground lift locations.
        db.executemany("INSERT INTO place VALUES (?,?,?,?)", [
            ("대전역", "도시철도 1번 출구", 36.3314374, 127.4327435),
            ("시청역", "도시철도 2번 출구", 36.351256, 127.3862931),
            ("현충원역", "도시철도 출입구", 36.3592271, 127.3212047),
        ])
        db.execute("CREATE INDEX nearby ON merchant(lat,lon) WHERE lat IS NOT NULL")
        total, mapped = db.execute("SELECT count(*),count(lat) FROM merchant").fetchone()
        if not mapped or mapped > total:
            raise ValueError("No usable address matches. Check the source files.")
    db.close()
    stage.replace(output)
    print(f"Raw {raw:,} | Unique {total:,} | Mapped {mapped:,} ({mapped/total:.1%}) | Address only {total-mapped:,}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("merchants", "stores", "output"):
        parser.add_argument(arg, type=Path)
    options = parser.parse_args()
    build(options.merchants, options.stores, options.output)
