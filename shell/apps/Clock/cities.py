"""Read and edit Clock's ordered cities. Today seeds this file only on first use."""
import datetime
import fcntl
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import unicodedata
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError, available_timezones


def coordinates():
    where = {}

    def degrees(value, digits):
        return (-1 if value[0] == '-' else 1) * (
            int(value[1:digits+1]) + int(value[digits+1:digits+3]) / 60
            + int(value[digits+3:] or 0) / 3600)

    path = Path(os.environ.get("TAKUMI_ZONEINFO", "/usr/share/zoneinfo")) / "zone.tab"
    try:
        for line in path.read_text().splitlines():
            fields = line.split("\t")
            if len(fields) < 3:
                continue
            match = re.fullmatch(r"([+-]\d{4,6})([+-]\d{5,7})", fields[1])
            if match:
                where[fields[2]] = [round(degrees(match[1], 2), 2), round(degrees(match[2], 3), 2)]
    except (OSError, ValueError):
        pass
    return where


def folded(text):
    """Lower case, accents and the zone database's underscores gone: "São_Paulo" is "sao paulo"."""
    text = unicodedata.normalize("NFD", text.replace("_", " ")).encode("ascii", "ignore").decode()
    return " ".join(text.casefold().split())


def zone_of(city, value):
    """The city's name and time zone. The zone given is used when it is one; otherwise the city is looked for
    among the zone database's cities (Kampala is Africa/Kampala), those with a place in zone.tab first. A zone
    typed as the name (America/Chicago) is listed by its city (Chicago)."""
    def valid(zone):
        try:
            ZoneInfo(zone)
            return "/" in zone or zone == "UTC"
        except (ZoneInfoNotFoundError, ValueError):
            return False
    if not valid(value):
        zones = [z for z in available_timezones() if "/" in z and not z.startswith(("Etc/", "SystemV/", "posix/", "right/"))]
        want = folded(city.split("/")[-1])
        found = [z for z in zones if folded(z.split("/")[-1]) == want]
        if not found:
            raise ValueError("No city or time zone called " + city)
        where = coordinates()
        value = sorted(found, key=lambda z: (z not in where, len(z), z))[0]
        if "/" not in city and city == city.lower():   # "seoul" is listed as the database spells it: Seoul
            city = value.split("/")[-1].replace("_", " ")
    if "/" in city:
        city = city.split("/")[-1].replace("_", " ")
    return city, value


def edit(items, action, city, value):
    if action == "load":
        return city
    names = [item["city"].casefold() for item in items]
    if action == "add":
        city, value = zone_of(city, value)
        if city.casefold() in names:
            raise ValueError(city + " is already listed")
        items.append({"city": city, "zone": value})
        return city

    if city.casefold() not in names:
        raise ValueError("City no longer listed")
    i = names.index(city.casefold())
    if action == "remove":
        items.pop(i)
    elif action == "move" and value in ("-1", "1"):
        j = i + int(value)
        if 0 <= j < len(items):
            items[i], items[j] = items[j], items[i]
    else:
        raise ValueError("Unknown city action")
    return city


def saved(path, seed, action, city, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    # Opening multiple windows must not lose intervening edits. Lock the
    # directory because replacing the city file changes its inode.
    directory = os.open(path.parent, os.O_RDONLY)
    try:
        fcntl.flock(directory, fcntl.LOCK_EX)
        first = not path.exists()
        items = ([{"city": c["city"], "zone": c["zone"]} for c in seed]
                 if first else json.loads(path.read_text()))
        if not isinstance(items, list) or not all(
                isinstance(item, dict) and all(isinstance(item.get(k), str) and item[k]
                                               for k in ("city", "zone")) for item in items):
            raise ValueError("Invalid city list")
        name = edit(items, action, city, value)
        if first or action != "load":
            with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as tmp:
                try:
                    json.dump(items, tmp, indent=2)
                    tmp.flush()
                    os.replace(tmp.name, path)
                finally:
                    Path(tmp.name).unlink(missing_ok=True)
        return items, name
    finally:
        os.close(directory)


def describe(items, base, home):
    where = coordinates()
    now = datetime.datetime.now(datetime.timezone.utc)
    rows = []
    for item in items:
        zone = item["zone"]
        try:
            offset = int(now.astimezone(ZoneInfo(zone)).utcoffset().total_seconds())
        except (ZoneInfoNotFoundError, ValueError):
            continue
        delta = offset - base
        h, m = divmod(abs(delta) // 60, 60)
        diff = ("+" if delta >= 0 else "−") + f"{h} h" + (f" {m} min" if m else "")
        row = dict(city=item["city"], zone=zone, offset=offset, diff=diff if delta else "Same time")
        if zone in where:
            row["lat"], row["lon"] = where[zone]
        rows.append(row)
    return {"cities": rows, "home": where.get(home)}


if __name__ == "__main__":
    path, seed, base, home, action, city, value = sys.argv[1:]
    try:
        cities, name = saved(Path(path), json.loads(seed), action, city, value)
        print(json.dumps(dict(describe(cities, int(base), home), city=name)))
    except (OSError, ValueError, KeyError, TypeError) as error:
        message = str(error) if type(error) is ValueError else "Could not read or save the city list"
        print(json.dumps({"error": message}))
        sys.exit(1)
