"""Read and edit Clock's ordered cities. Today seeds this file only on first use, and shows its own cities in
this order (takumi clock today)."""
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


def table():
    """Takumi's table of cities (default/clock/cities.tsv): city, other names, country code, zone, lat, lon, the
    biggest first. The tree this file is in first, then the installed one, then the copy takumi update keeps in
    ~/.local/share/takumi, so a system whose shell is newer than its table still finds Boston; none is an empty
    table, and then only the zone database's own cities can be added."""
    here = Path(__file__).resolve().parents[3] / "default" / "clock" / "cities.tsv"
    kept = Path(os.environ.get("TAKUMI_SOURCE") or Path.home() / ".local/share/takumi") / "default/clock/cities.tsv"
    for path in (Path(os.environ["TAKUMI_CITIES"]) if os.environ.get("TAKUMI_CITIES") else here,
                 Path("/usr/share/takumi/default/clock/cities.tsv"), kept):
        try:
            rows = []
            for line in path.read_text(encoding="utf-8").splitlines():
                fields = line.split("\t")
                if line.startswith("#") or len(fields) < 6:
                    continue
                try:
                    lat, lon = round(float(fields[4]), 2), round(float(fields[5]), 2)
                except ValueError:
                    continue
                others = [o.strip() for o in fields[1].split(",") if o.strip()]
                rows.append(dict(city=fields[0], others=others, country=fields[2], zone=fields[3], lat=lat, lon=lon))
            return rows
        except OSError:
            continue
    return []


def in_table(rows, name):
    """The table's row a name means: the city or one of its other names, any case or accent; the biggest first."""
    want = folded(name)
    for row in rows:
        if folded(row["city"]) == want or any(folded(o) == want for o in row["others"]):
            return row
    return None


def folded(text):
    """Lower case, accents and the zone database's underscores gone: "São_Paulo" is "sao paulo"."""
    text = unicodedata.normalize("NFD", text.replace("_", " ")).encode("ascii", "ignore").decode()
    return " ".join(text.casefold().split())


class Refused(ValueError):
    """A sentence for the person, with the name it is about kept apart so the window can translate it."""
    def __init__(self, text, name=""):
        super().__init__(text.replace("{name}", name))
        self.text, self.name = text, name


def canonical(zone):
    """The zone as the database spells it: "america/chicago" is America/Chicago, on any file system."""
    if not zone:
        return None
    want = zone.casefold()
    for z in available_timezones():
        if z.casefold() == want:
            return z
    return None


def zone_of(city, value):
    """The city's name and time zone. The zone given is used when it is one; otherwise the city is looked for in
    Takumi's table of cities (Boston is America/New_York), then among the zone database's cities (Kampala is
    Africa/Kampala), those with a place in zone.tab first. A zone typed as the name (America/Chicago) is listed
    by its city (Chicago)."""
    def valid(zone):
        try:
            ZoneInfo(zone)
            return "/" in zone or zone == "UTC"
        except (ZoneInfoNotFoundError, ValueError):
            return False
    value = canonical(value) or value
    if not valid(value) and "/" not in city:
        row = in_table(table(), city)   # Boston, Kyoto, New Delhi: places the zone database does not name
        if row and canonical(row["zone"]):
            return row["city"], canonical(row["zone"])
    if not valid(value):
        zones = [z for z in available_timezones() if "/" in z and not z.startswith(("Etc/", "SystemV/", "posix/", "right/"))]
        want = folded(city.split("/")[-1])
        found = [z for z in zones if folded(z.split("/")[-1]) == want]
        if not found:
            raise Refused("No city or time zone called {name}", city)
        where = coordinates()
        value = sorted(found, key=lambda z: (z not in where, len(z), z))[0]
        if "/" not in city:   # "seoul" or "SEOUL" is listed as the database spells it: Seoul
            city = value.split("/")[-1].replace("_", " ")
    if "/" in city:   # a zone typed as the name is listed by its city, as the database spells it
        city = value.split("/")[-1].replace("_", " ")
    return city, value


def edit(items, action, city, value):
    if action == "load":
        return city, None
    names = [item["city"].casefold() for item in items]
    if action == "add":
        city, value = zone_of(city, value)
        if city.casefold() in names:
            raise Refused("{name} is already listed", city)
        items.append({"city": city, "zone": value})
        return city, None
    if action == "restore":   # Undo after a remove: the city back where it was, by its own zone
        zone, _, at = value.partition("\t")
        zone = canonical(zone)
        if not zone or not at.isdigit():
            raise ValueError("Unknown city action")
        if city.casefold() in names:
            raise Refused("{name} is already listed", city)
        items.insert(min(int(at), len(items)), {"city": city, "zone": zone})
        return city, None

    if city.casefold() not in names:
        raise ValueError("City no longer listed")
    i = names.index(city.casefold())
    if action == "remove":
        return city, dict(items.pop(i), at=i)
    elif action == "move" and value in ("-1", "1"):
        j = i + int(value)
        if 0 <= j < len(items):
            items[i], items[j] = items[j], items[i]
    elif action == "place" and value.isdigit():   # dragged to a place in the list: it lands there, the rest make room
        items.insert(min(int(value), len(items) - 1), items.pop(i))
    else:
        raise ValueError("Unknown city action")
    return city, None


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
        name, removed = edit(items, action, city, value)
        if first or action != "load":
            with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as tmp:
                try:
                    json.dump(items, tmp, indent=2)
                    tmp.flush()
                    os.replace(tmp.name, path)
                finally:
                    Path(tmp.name).unlink(missing_ok=True)
        return items, name, removed
    finally:
        os.close(directory)


def describe(items, base, home, rows=None):
    """Each city with its offset, and where it is: the table's own place for a city it has in that zone (Kyoto
    is not Tokyo), else the zone's city in zone.tab."""
    where = coordinates()
    rows = table() if rows is None else rows
    places = {(folded(r["city"]), r["zone"]): [r["lat"], r["lon"]] for r in reversed(rows)}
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
        place = places.get((folded(item["city"]), zone)) or where.get(zone)
        if place:
            row["lat"], row["lon"] = place
        rows.append(row)
    return {"cities": rows, "home": where.get(home)}


if __name__ == "__main__":
    path, seed, base, home, action, city, value = sys.argv[1:]
    try:
        cities, name, removed = saved(Path(path), json.loads(seed), action, city, value)
        rows = table()
        out = dict(describe(cities, int(base), home, rows), city=name, removed=removed)
        if action == "load":   # the window suggests from the same table as it types (ClockPage.qml)
            out["places"] = [[r["city"], ", ".join(r["others"]), r["country"], r["zone"], r["lat"], r["lon"]] for r in rows]
        print(json.dumps(out))
    except Refused as error:
        print(json.dumps({"error": error.text, "name": error.name}))
        sys.exit(1)
    except (OSError, ValueError, KeyError, TypeError) as error:
        message = str(error) if type(error) is ValueError else "Could not read or save the city list"
        print(json.dumps({"error": message}))
        sys.exit(1)
