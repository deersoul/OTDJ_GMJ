"""Build a minimal Daejeon Onnuri feed from SEMAS 3060079."""
import csv
import hashlib
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

import build_catalog as bc
import build_good_price as gp
import refresh


def identity(*fields):
    return hashlib.sha256("\0".join(fields).encode()).hexdigest()[:24]


def same_unit(a, b):
    if not gp.compatible(a, b):
        return False
    for pattern in (r"([A-Za-z0-9]+)\s*동\b", r"([A-Za-z]?\d+)\s*호(?!선)"):
        x, y = (set(re.findall(pattern, s.upper())) for s in (a, b))
        if x and y and x != y:
            return False
    return True


def category(industry, goods):
    for pattern, group in ((r"카페|베이커리|제빵", "카페·빵집"),
                           (r"미용|이용원|헤어", "미용")):
        if re.search(pattern, goods):
            return group
    return bc.category(goods + " " + industry)


def collect(rows, merchants):
    aliases = dict(refresh.aliases(merchants))
    local, shops = defaultdict(list), {}
    for mid, name, address, _ in merchants:
        key = gp.key(name, address)
        if key and mid not in aliases:
            local[key].append((mid, address))
    candidates = defaultdict(list)
    for r in rows:
        if r["시도"].strip() not in ("대전", "대전광역시"):
            continue
        n, a, industry, goods, market, paper, digital = (
            " ".join(r[k].split()) for k in ("가맹점명", "주소", "업종", "취급품목",
              "소속 시장명(또는 상점가)", "지류형 가맹 여부", "디지털형 가맹 여부"))
        if not {paper, digital} <= {"Y", "N"}:
            raise ValueError("Unknown payment flag")
        flags = 2 * (paper == "Y") + 4 * (digital == "Y")
        key = gp.key(n, a)
        if not (flags and n and a) or (key and key[1][0] != r["시군구"].strip()):
            continue
        sid = "o" + identity(n, a)
        if sid in shops:
            shops[sid][6] |= flags
            continue
        building = "|".join(s or "" for s in key[1]) if key else None
        shops[sid] = [sid, n, a, category(industry, goods), industry, market, flags,
                      None, building, False]
        if key:
            candidates[key].append(sid)
    for key, ids in candidates.items():
        if len(ids) == 1 and len(local[key]) == 1:
            mid, address = local[key][0]
            row = shops[ids[0]]
            if same_unit(address, row[2]):
                row[7] = mid
    return shops


def export(source, merchants, prices, dates, dest):
    entries = {}
    for row in bc.read_csv(merchants):
        fields = tuple(" ".join(row[k].split()) for k in ("가맹점명", "주소", "업종명"))
        entries[identity(*fields)] = fields
    records = [(i, *v) for i, v in entries.items()]
    try:
        source.read_bytes().decode("utf-8-sig")
        encoding = "utf-8-sig"
    except UnicodeDecodeError:
        encoding = "cp949"
    with source.open(encoding=encoding, newline="") as f:
        shops = collect(csv.DictReader(f), records)
    for sid, _ in gp.match(bc.read_csv(prices), ((i, n, a, None, None) for i, n, a, *_ in shops.values())):
        shops[sid][9] = True
    matched = sum(x[7] is not None for x in shops.values())
    print(dates, "shops", len(shops), "linked", matched)
    if not (7000 < len(shops) < 35000 and matched > 4000):
        raise ValueError("Unexpected Onnuri coverage")
    data = json.dumps(dict(dates=dates, rows=sorted(shops.values())),
                      ensure_ascii=False, separators=(",", ":")).encode()
    if len(data) > 5_000_000:
        raise ValueError("Oversized snapshot")
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "onnuri.json").write_bytes(data)
    (dest / "onnuri.sha256").write_bytes(hashlib.sha256(data).hexdigest().encode())


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    with refresh.session() as client:
        src, day = refresh.fetch(client, "3060079", folder)
        local_file, local_day = refresh.fetch(client, "15178402", folder)
        good, good_day = refresh.fetch(client, "3045247", folder)
    export(src, local_file, good, dict(onnuri=str(day), catalog=str(local_day),
                                       good=str(good_day)), Path(sys.argv[2]))
