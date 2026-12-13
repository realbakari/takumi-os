"""Read and edit Clock's ordered cities. Today seeds this file only on first use."""
import datetime
import fcntl
import json
import os
from pathlib import Path
import re
import sys
import tempfile
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError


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


def edit(items, action, city, value):
    if action == "load":
        return
    names = [item["city"].casefold() for item in items]
    if action == "add":
        if city.casefold() in names:
            raise ValueError("Already listed")
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError("Unknown time zone")
        items.append({"city": city, "zone": value})
        return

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
        edit(items, action, city, value)
        if first or action != "load":
            with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as tmp:
                try:
                    json.dump(items, tmp, indent=2)
                    tmp.flush()
                    os.replace(tmp.name, path)
                finally:
                    Path(tmp.name).unlink(missing_ok=True)
        return items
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
        cities = saved(Path(path), json.loads(seed), action, city, value)
        print(json.dumps(describe(cities, int(base), home)))
    except (OSError, ValueError, KeyError, TypeError) as error:
        message = str(error) if type(error) is ValueError else "Could not read or save the city list"
        print(json.dumps({"error": message}))
        sys.exit(1)
