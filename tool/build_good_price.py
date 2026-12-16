"""Join MOIS 3045247 to the build_catalog.py snapshot, never by name alone."""
import re
from collections import defaultdict

from build_catalog import building


def key(name, address):
    normalized = re.sub(r"\s+", "", name).casefold()
    road = building(re.sub(r"([로길])\s+(\d+번길)", r"\1\2", address))
    if normalized and road:
        return normalized, road


def compatible(left, right):
    for pattern in (r"(지하\s*\d+|\d+)\s*층", r"(\d+)\s*호(?!선)"):
        units = [{re.sub(r"\s+", "", u) for u in re.findall(pattern, a)} for a in (left, right)]
        if all(units) and units[0] != units[1]:
            return False
    return True


def match(rows, merchants):
    official = defaultdict(list)
    for row in rows:
        if row["시도"].strip() not in ("대전", "대전광역시"):
            continue
        k = key(row["업소명"], row["주소"])
        if k and k[1][0] == row["시군"].strip():
            official[k].append(row["주소"])
    candidates = defaultdict(list)
    for ident, name, address, lat, lon in merchants:
        k = key(name, address)
        if k in official:
            candidates[k].append((ident, address, lat, lon))
    for k, matches in candidates.items():
        if len(official[k]) != 1 or len(matches) != 1:
            continue
        ident, address, lat, lon = matches[0]
        if compatible(official[k][0], address):
            yield ident, (int(lat * 100), int(lon * 100)) if lat and lon else None
