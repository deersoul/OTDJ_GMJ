"""Match public business phone numbers to the server catalog, never to GPS points."""
import argparse
import csv
import io
import json
import re
import sqlite3
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path

from build_catalog import building

PORTAL = "https://www.data.go.kr"
FUEL = "15129441"
# File IDs on data.go.kr. Accept only named phone columns, never fax or owner fields.
FOOD = ("업소명", "소재지(도로명)", "소재지전화")
CLINIC = ("의료기관명", "의료기관주소(도로명)", "의료기관전화번호")
PHARMACY = ("약국명칭", "약국소재지(도로명)", "약국전화번호")
FILES = {
    "15054199": CLINIC, "3060378": CLINIC, "3033799": CLINIC,
    "3081010": PHARMACY, "3033806": PHARMACY,
    "15155034": ("약국명", "주소", "전화번호"),
    "15035706": ("안경업소명칭", "사업장소재지(도로명)", "사업장전화번호"),
    "15104537": FOOD, "15139462": FOOD, "15139463": FOOD,
    "15142545": FOOD, "15067212": FOOD,
    "15104114": ("업소명", "소재지(도로명)", "소재지전화번호"),
    "15006911": ("업소명", "영업소 주소(도로명)", "소재지전화"),
    "15006814": ("업소명", "영업소주소(도로명)", "소재지전화"),
    "15113322": ("업소명", "업소소재지", "소재지전화"),
    "15113265": ("사업장명", "도로명주소", "소재지전화"),
}


def download(dest):
    import requests
    dest.mkdir(parents=True, exist_ok=True)
    with requests.Session() as session:
        def get(url, params=None):
            r = session.get(PORTAL + url, params=params, timeout=40)
            r.raise_for_status()
            return r

        dates = {}
        for code in FILES:
            page = f"/data/{code}/fileData.do"
            token = re.search(r"fn_fileDataDown\('" + code + r"',\s*'(uddi:[a-f0-9-]+)'",
                              get(page).content.decode("utf-8"))
            if not token:
                raise ValueError(f"Missing download link for {code}")
            info = session.post(PORTAL + "/tcs/dss/selectFileDataDownload.do",
                data=dict(publicDataDetailPk=token[1], publicDataPk=code, atchFileId="",
                          fileDetailSn=1, publicDataTyCode="PR0051"),
                headers={"Referer": PORTAL + page, "X-Requested-With": "XMLHttpRequest"},
                timeout=30).json()
            title = info["dataSetFileDetailInfo"]["dataNm"]
            if "대전광역시" not in title or not re.fullmatch(r"FILE_\d+", info["atchFileId"]):
                raise ValueError(f"Unexpected file for {code}")
            dates[code] = date.fromisoformat(title[-8:]).isoformat()
            raw = get("/cmm/cmm/fileDownload.do",
                      dict(atchFileId=info["atchFileId"], fileDetailSn=1)).content
            (dest / f"{code}.csv").write_bytes(raw)
            print(code, title)

        header = get("/download/columList.json", dict(pk=FUEL, ext="JSON")).json()
        count = int(header["totalCount"])
        if not 1000 < count < 50000:
            raise ValueError("Unexpected fuel station count")
        fuel = []
        for page in range(1, (count + 9999) // 10000 + 1):
            table = header["tableVO"]
            rows = get("/download/standard.json", dict(publicDataPk=FUEL,
                colNmList=table["colNmList"], svcTableNm=table["svcTableNm"],
                totalCount=count, perPage=10000, page=page)).json()
            for r in rows:
                if r["CTPV_NM"] == "대전광역시":
                    fuel.append([r[k] for k in ("CONM_NM", "LCTN_ROAD_NM", "TELNO", "DATA_CRTR_YMD")])
        if not fuel:
            raise ValueError("Missing Daejeon station data")
        (dest / "fuel.json").write_text(json.dumps(fuel, ensure_ascii=False), encoding="utf8")
        (dest / "dates.json").write_text(json.dumps(dates), encoding="utf8")


def public_records(dest):
    dates = json.loads((dest / "dates.json").read_text(encoding="utf8"))
    for code, columns in FILES.items():
        raw = (dest / f"{code}.csv").read_bytes()
        try:
            data = raw.decode("utf-8-sig")
        except UnicodeDecodeError:
            data = raw.decode("cp949")
        rows = csv.DictReader(io.StringIO(data, newline=""))
        if not set(columns).issubset(rows.fieldnames or ()):
            raise ValueError(f"Unexpected columns for {code}")
        for row in rows:
            if row.get("공개여부", "Y") != "Y" or None in row:
                continue
            yield *(row[k] for k in columns), code, dates[code]
    for name, address, phone, day in json.loads((dest / "fuel.json").read_text(encoding="utf8")):
        yield name, address, phone, FUEL, day


def number(value):
    if not value or not re.fullmatch(r"[0-9()\s-]+", value):
        return None
    digits = re.sub(r"\D", "", value)
    match = re.fullmatch(r"(042)([2-9]\d{2,3})(\d{4})|(070)(\d{4})(\d{4})|"
                         r"(050[2-8])(\d{3,4})(\d{4})|(1[568]\d{2})(\d{4})", digits)
    if match and len(set(digits[-7:])) > 1:
        return "-".join(filter(None, match.groups()))
    return None


def key(name, address):
    # The Yuseong public hygiene file omits the space after the district.
    road = building(re.sub(r"^(대전(?:광역시)?\s*(?:동구|중구|서구|대덕구|유성구))(?=\S)",
                           r"\1 ", address or ""))
    normalized = "".join((name or "").casefold().split())
    if normalized and road:
        return normalized, road
    return None


def matches(merchants, records):
    by_key = defaultdict(list)
    for mid, name, address in merchants:
        k = key(name, address)
        if k:
            by_key[k].append((mid, address))
    contacts = defaultdict(dict)
    for name, address, phone, source, day in records:
        k = key(name, address)
        business = number(phone)
        if not business or k not in by_key or len(by_key[k]) != 1:
            continue
        mid, target = by_key[k][0]
        for pattern in (r"(지하\s*\d+|\d+)층", r"(\d+)호\b"):
            left, right = (re.search(pattern, v) for v in (address, target))
            if left and right and left[1].replace(" ", "") != right[1].replace(" ", ""):
                break
        else:
            if not re.fullmatch(r"[a-f0-9]{24}", mid) or source not in (*FILES, FUEL):
                raise ValueError("Unexpected merchant or source")
            updated = date.fromisoformat(day)
            if updated > date.today():
                raise ValueError("Future source date")
            current = contacts[mid].get(business)
            if not current or current[0] < updated:
                contacts[mid][business] = (updated, source)
    for mid, phones in sorted(contacts.items()):
        if len(phones) == 1:
            phone, (day, source) = next(iter(phones.items()))
            yield mid, phone, source, day


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("catalog", type=Path)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--download", action="store_true")
    args = parser.parse_args()
    dest = args.directory
    if args.download:
        download(dest)
    with sqlite3.connect(args.catalog.resolve().as_uri() + "?mode=ro", uri=True) as db:
        records = list(matches(db.execute("select id,name,address from merchant"), public_records(dest)))
    if not records:
        raise ValueError("No matches")
    print(len(records), Counter(row[2] for row in records))
    values = ",\n".join(f"('{mid}','{phone}','{source}','{day}')" for mid, phone, source, day in records)
    script = f"""begin;
select pg_advisory_xact_lock(15178402);
create temporary table incoming (like ontong.contact including all) on commit drop;
insert into pg_temp.incoming(merchant_id,phone,source_id,source_date) values
{values};
do $$
begin
 if (select count(*) from pg_temp.incoming) < (select count(*)*.75 from ontong.contact)
    or exists (select 1 from pg_temp.incoming i where not exists
      (select from ontong.merchant m where m.id=i.merchant_id))
 then raise exception 'Verify source coverage and catalog version'; end if;
end $$;
delete from ontong.contact;
insert into ontong.contact select * from pg_temp.incoming;
update ontong.version set updated_at=now();
analyze ontong.contact;
commit;
"""
    (dest / "contacts.sql").write_text(script, encoding="utf8")


if __name__ == "__main__":
    main()
