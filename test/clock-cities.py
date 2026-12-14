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
        proc = subprocess.run([sys.executable, "shell/apps/Clock/cities.py", str(path),
                               json.dumps(seed), "0", "Asia/Tokyo", action, city, value],
                              text=True, capture_output=True)
        data = json.loads(proc.stdout)
        if fail:
            assert proc.returncode == 1 and data["error"]
            return
        assert proc.returncode == 0, data
        assert data["home"] == [35.65, 139.74], data
        assert all(c["offset"] == 32400 for c in data["cities"])
        return [c["city"] for c in data["cities"]]

    assert run() == ["Tokyo", "Tokyo station"]
    seed.clear()
    assert run("add", "Tokyo east", "Asia/Tokyo") == ["Tokyo", "Tokyo station", "Tokyo east"]
    assert run("move", "Tokyo station", "-1") == ["Tokyo station", "Tokyo", "Tokyo east"]
    assert run("move", "Tokyo station", "-1") == ["Tokyo station", "Tokyo", "Tokyo east"]
    assert run("move", "Tokyo station", "1") == ["Tokyo", "Tokyo station", "Tokyo east"]
    assert run("remove", "Tokyo") == ["Tokyo station", "Tokyo east"]
    assert run() == ["Tokyo station", "Tokyo east"]
    # A city outside the Clock's own list is found in the zone database, and a zone typed as the name is listed
    # by its city; the same city again, under either name, is refused.
    assert run("add", "seoul", "seoul") == ["Tokyo station", "Tokyo east", "Seoul"]
    data = json.loads(path.read_text())
    assert data[-1] == {"city": "Seoul", "zone": "Asia/Seoul"}, data
    assert run("add", "Asia/Jayapura", "Asia/Jayapura") == ["Tokyo station", "Tokyo east", "Seoul", "Jayapura"]
    run("add", "SEOUL", "Asia/Seoul", fail=True)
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
