"""Build a public, data-only refresh for the read-only Supabase catalog."""
import csv
import hashlib
import io
import json
import re
import sqlite3
import sys
import zipfile
from collections import defaultdict
from datetime import date
from pathlib import Path
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry
import build_catalog
import build_contacts
import build_good_price

PORTAL = "https://www.data.go.kr"


def fetch(session, code, folder):
    page = f"{PORTAL}/data/{code}/fileData.do"
    html = session.get(page, timeout=45)
    html.raise_for_status()
    token = re.search(r"fn_fileDataDown\('" + code + r"',\s*'(uddi:[a-f0-9-]+)'", html.content.decode())
    info = session.post(PORTAL + "/tcs/dss/selectFileDataDownload.do",
        data=dict(publicDataDetailPk=token[1], publicDataPk=code, atchFileId="",
                  fileDetailSn=1, publicDataTyCode="PR0051"),
        headers={"Referer": page, "X-Requested-With": "XMLHttpRequest"}, timeout=45).json()
    title = info["dataSetFileDetailInfo"]["dataNm"]
    if not re.fullmatch(r"FILE_\d+", info["atchFileId"]) or {
        "3060079": "온누리상품권", "15083033": "상가", "15178402": "대전광역시", "3045247": "착한가격업소"
    }[code] not in title:
        raise ValueError(title)
    day = date.fromisoformat(title[-8:])
    if day > date.today():
        raise ValueError(day)
    filename = folder / f"{code}-{day}.csv"
    if filename.exists():
        return filename, day
    print(title, flush=True)
    with session.get(PORTAL + "/cmm/cmm/fileDownload.do",
                     params=dict(atchFileId=info["atchFileId"], fileDetailSn=1),
                     timeout=180, stream=True) as r:
        r.raise_for_status()
        tmp = filename.with_suffix(".part")
        with tmp.open("wb") as f:
            for block in r.iter_content(1024 * 1024):
                f.write(block)
    if zipfile.is_zipfile(tmp):
        with zipfile.ZipFile(tmp) as z:
            members = []
            for m in z.infolist():
                name = m.filename if m.flag_bits & 2048 else m.filename.encode("cp437").decode("cp949")
                if "대전" in name and name.endswith(".csv"):
                    members.append(m)
            if len(members) != 1:
                raise ValueError("Missing Daejeon CSV")
            filename.write_bytes(z.read(members[0]))
        tmp.unlink()
    else:
        tmp.replace(filename)
    return filename, day


def session():
    s = requests.Session()
    s.mount("https://", HTTPAdapter(max_retries=Retry(total=3, backoff_factor=2,
        status_forcelist=[429, 500, 502, 503, 504])))
    return s


def aliases(merchants):
    """Collapse address spelling variants, never co-located names alone."""
    groups = defaultdict(list)
    for mid, name, address, industry in merchants:
        match = build_catalog.ROAD.match(address)
        if match:
            groups[(name, industry, match.groups())].append((mid, address[match.end():]))
    for (name, _, _), entries in groups.items():
        if len(entries) != 2 or not name.strip():
            continue
        details = []
        for mid, tail in entries:
            simple = re.sub(r"\s+", "", tail)
            # Reject compound units, ranges and conflicting block qualifiers.
            if re.search(r"\d[,~/-]\d|\d(?:층|호)[,~/-]\d|[동관]제?\d|[0-9A-Za-z]동", simple):
                break
            floor = re.findall(r"(?:지하|B)?\d+층", simple, re.I)
            unit = re.findall(r"(?:[A-Za-z]-?)?\d+호", simple)
            if len(floor) > 1 or len(unit) > 1:
                break
            rest = re.sub(r"\([^()]*동(?:,[^()0-9]*)?\)$", "", simple)
            for text in floor + unit + [name.replace(" ", "")]:
                rest = rest.replace(text, "")
            rest = rest.strip(" ,")
            details.append((mid, floor, unit, rest, len(simple)))
        if len(details) != 2:
            continue
        a, b = details
        if a[3] != b[3] or any(a[i] and b[i] and a[i] != b[i] for i in (1, 2)):
            continue
        if a[1:3] != b[1:3] and not any(a[i] and a[i] == b[i] for i in (1, 2)):
            continue
        winner, other = sorted(details, key=lambda x: (not x[2], not x[1], -x[4], x[0]))
        yield other[0], winner[0]


def export(db_path, prices, directory, dates, dest):
    with sqlite3.connect(db_path.resolve().as_uri() + "?mode=ro", uri=True) as db:
        duplicate = dict(aliases(db.execute("select id,name,address,industry from merchant")))
        rows = [row for row in db.execute("select id,name,address,lat,lon from merchant")
                if row[0] not in duplicate]
        phone = list(build_contacts.matches((r[:3] for r in rows), build_contacts.public_records(directory)))
        with prices.open(encoding="utf-8-sig", newline="") as f:
            good = sorted(i for i, _ in build_good_price.match(csv.DictReader(f), rows))
        buildings = db.execute("select key,lat,lon from building order by key").fetchall()
        places = db.execute("select name,detail,lat,lon from place where detail like '%동네 중심' order by name,detail").fetchall()
    print("buildings, places, duplicates, designated, phones:", len(buildings), len(places),
          len(duplicate), len(good), len(phone))
    if not (25000 < len(buildings) < 60000 and 170 < len(places) < 350
            and 100 <= len(duplicate) <= 4000 and 150 < len(good) < 2000
            and 2000 <= len(phone) < 25000):
        raise ValueError("Abnormal feed counts")
    contacts = [[i, n, s, d.isoformat()] for i, n, s, d in phone]
    dates.update(phoneMin=min(p[3] for p in contacts), phoneMax=max(p[3] for p in contacts))
    payload = dict(dates=dates, buildings=buildings, places=places, aliases=sorted(duplicate.items()),
                   prices=good, contacts=contacts)
    dest.mkdir(parents=True, exist_ok=True)
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode()
    if len(raw) >= 5_000_000:
        raise ValueError("Oversized snapshot")
    (dest / "data.json").write_bytes(raw)
    (dest / "digest.txt").write_bytes(hashlib.sha256(raw).hexdigest().encode())
    print(dates, len(raw), hashlib.sha256(raw).hexdigest())


def refresh(folder, target, reuse=False):
    folder.mkdir(parents=True, exist_ok=True)
    with session() as s:
        merchants, source = fetch(s, "15178402", folder)
        prices, price_day = fetch(s, "3045247", folder)
        stores, points_day = fetch(s, "15083033", folder)
    catalog = folder / "server.db"
    build_catalog.build(merchants, stores, catalog)
    if not reuse:
        build_contacts.download(folder / "phones")
    export(catalog, prices, folder / "phones",
           dict(catalog=str(source), points=str(points_day), good=str(price_day)), target)


if __name__ == "__main__":
    refresh(Path(sys.argv[1]), Path(sys.argv[2]))
