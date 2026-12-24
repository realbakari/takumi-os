"""Clock's real storage helper, isolated from the cities pinned in Today."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


with tempfile.TemporaryDirectory() as tmp:
    os.environ["TAKUMI_ZONEINFO"] = tmp
    (Path(tmp) / "zone.tab").write_text("JP\t+353916+1394441\tAsia/Tokyo\n")
    path = Path(tmp) / "world-clocks.json"
    seed = [{"city": "Tokyo", "zone": "Asia/Tokyo", "offset": 0},
            {"city": "Tokyo station", "zone": "Asia/Tokyo"}]

    def run(action="load", city="", value="", *, fail=False):
        prior = json.loads(path.read_text()) if action == "remove" and not fail else []
        proc = subprocess.run([sys.executable, "shell/apps/Clock/cities.py", str(path),
                               json.dumps(seed), "0", "Asia/Tokyo", action, city, value],
                              text=True, capture_output=True)
        data = json.loads(proc.stdout)
        if fail:
            assert proc.returncode == 1 and data["error"]
            return
        assert proc.returncode == 0, data
        if action == "remove":
            at = next(i for i, item in enumerate(prior) if item["city"] == city)
            assert data["removed"] == dict(prior[at], at=at)
        else:
            assert data["removed"] is None
        assert data["home"] == [35.65, 139.74], data
        assert all(c["offset"] == 32400 for c in data["cities"])
        return [c["city"] for c in data["cities"]]

    assert run() == ["Tokyo", "Tokyo station"]
    seed.clear()
    assert run("add", "Tokyo east", "Asia/Tokyo") == ["Tokyo", "Tokyo station", "Tokyo east"]
    assert run("move", "Tokyo station", "-1") == ["Tokyo station", "Tokyo", "Tokyo east"]
    assert run("move", "Tokyo station", "-1") == ["Tokyo station", "Tokyo", "Tokyo east"]
    assert run("move", "Tokyo station", "1") == ["Tokyo", "Tokyo station", "Tokyo east"]
    # Dragged to a place: it lands there and the others make room; past the end is the end.
    assert run("place", "Tokyo", "2") == ["Tokyo station", "Tokyo east", "Tokyo"]
    assert run("place", "Tokyo", "0") == ["Tokyo", "Tokyo station", "Tokyo east"]
    assert run("place", "Tokyo east", "9") == ["Tokyo", "Tokyo station", "Tokyo east"]
    assert run("place", "Tokyo east", "1") == ["Tokyo", "Tokyo east", "Tokyo station"]
    assert run("place", "Tokyo east", "2") == ["Tokyo", "Tokyo station", "Tokyo east"]
    run("place", "Tokyo", "-1", fail=True)
    run("place", "Nowhere", "0", fail=True)
    assert run("remove", "Tokyo") == ["Tokyo station", "Tokyo east"]
    assert run() == ["Tokyo station", "Tokyo east"]
    # A city outside the Clock's own list is found in the zone database, and a zone typed as the name is listed
    # by its city; the same city again, under either name, is refused.
    assert run("add", "seoul", "seoul") == ["Tokyo station", "Tokyo east", "Seoul"]
    data = json.loads(path.read_text())
    assert data[-1] == {"city": "Seoul", "zone": "Asia/Seoul"}, data
    assert run("add", "Asia/Jayapura", "Asia/Jayapura") == ["Tokyo station", "Tokyo east", "Seoul", "Jayapura"]
    run("add", "SEOUL", "Asia/Seoul", fail=True)
    # A zone typed in any case is the database's zone, and its city as the database spells it.
    assert run("add", "asia/pyongyang", "asia/pyongyang")[-1] == "Pyongyang"
    assert json.loads(path.read_text())[-1] == {"city": "Pyongyang", "zone": "Asia/Pyongyang"}
    run("remove", "Pyongyang")
    # Takumi's table of cities (default/clock/cities.tsv) knows places the zone database does not name, by any
    # of their names, and puts each on the map where it is, not at its zone's city; load hands the table over.
    assert run("add", "okinawa", "okinawa")[-1] == "Naha"
    assert json.loads(path.read_text())[-1] == {"city": "Naha", "zone": "Asia/Tokyo"}
    proc = subprocess.run([sys.executable, "shell/apps/Clock/cities.py", str(path), "[]", "0", "Asia/Tokyo",
                           "load", "", ""], text=True, capture_output=True)
    loaded = json.loads(proc.stdout)
    naha = next(c for c in loaded["cities"] if c["city"] == "Naha")
    assert [naha["lat"], naha["lon"]] == [26.21, 127.68], naha
    assert any(p[0] == "Kyoto" and p[3] == "Asia/Tokyo" for p in loaded["places"]), loaded["places"][:3]
    run("remove", "Naha")
    # Undo after a remove puts the city back where it was; a refusal names the city apart, for translation.
    before = [c["city"] for c in json.loads(path.read_text())]
    run("remove", "Tokyo east")
    assert run("restore", "Tokyo east", "Asia/Tokyo\t1") == before
    proc = subprocess.run([sys.executable, "shell/apps/Clock/cities.py", str(path), "[]", "0", "Asia/Tokyo",
                           "add", "Nowhere", "Nowhere"], text=True, capture_output=True)
    assert json.loads(proc.stdout) == {"error": "No city or time zone called {name}", "name": "Nowhere"}, proc.stdout
    run("remove", "Seoul")
    run("remove", "Jayapura")
    original = path.read_bytes()
    run("add", "Nowhere at all", "Nowhere at all", fail=True)
    run("add", "Unknown", "Bad/Zone", fail=True)
    run("add", "TOKYO EAST", "Asia/Tokyo", fail=True)
    run("move", "Tokyo", "1", fail=True)
    assert path.read_bytes() == original
    path.write_text("[")
    run("remove", "Tokyo east", fail=True)
    run("add", "Kyoto", "Asia/Tokyo", fail=True)
    assert path.read_text() == "["
