"""What the parts of Hands' engine share: where its files are and how they are written, its settings, Takumi's bash beside it
(lib/hands.sh, hands_bridge), and Takumi's own words in the person's language."""
from __future__ import annotations

import json
import os
import re
import subprocess
import threading
import time

import record

HANDS_SH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "hands.sh")
ALWAYS_MOST = 4000           # characters of the person's standing words the engine is told


def now_ms() -> int:
    return int(time.time() * 1000)


def run_dir() -> str:
    base = os.environ.get("XDG_RUNTIME_DIR") or os.path.join(record.state_dir(), "run")
    return os.path.join(base, "takumi", "hands")


def write_atomic(path: str, text: str) -> None:
    tmp = "%s.%d.%d.tmp" % (path, os.getpid(), threading.get_ident())
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
    os.replace(tmp, path)


def bridge(*args: str, stdin: str | None = None, timeout: float = 180) -> tuple[int, str]:
    """lib/hands.sh's hands_bridge: what the assistant already does in bash."""
    try:
        p = subprocess.run(["bash", "-c", '. "$0"; hands_bridge "$@"', HANDS_SH, *args], input=stdin,
                           capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""


def _config(name: str) -> str:
    try:
        with open(os.path.join(os.path.expanduser("~"), ".config", "takumi", name), encoding="utf-8") as f:
            return f.read()
    except (OSError, UnicodeError):
        return ""


def conf_get(key: str, default: str = "", name: str = "hands.toml") -> str:
    found = re.findall(r'^\s*%s\s*=\s*"([^"]*)"' % re.escape(key), _config(name), re.M)
    return (found[-1] if found else "") or default


def core_at_top() -> bool:
    """The Core's edge of the screen, as Settings keeps it (shell/Look/Style.qml, coreTop)."""
    return conf_get("core_place", name="shell.toml") == "top"


def text_scale() -> float:
    """The text size the person chose (takumi display text), against the one everything is drawn at: 1 is that."""
    found = re.findall(r"^\s*font_size\s*=\s*([\d.]+)", _config("shell.toml"), re.M)
    try:
        return max(10.0, min(20.0, float(found[-1]))) / 13 if found else 1.0
    except ValueError:
        return 1.0


def always() -> str:
    """What the person wants of Hands every time, in their own words: ~/.config/takumi/hands.md (takumi hands always)."""
    return _config("hands.md").strip()[:ALWAYS_MOST]


def language() -> str:
    """The person's language as Takumi reads it (lib/words.sh): "de", "pt_BR"; "" for English."""
    for v in ("TAKUMI_LANGUAGE", "LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        lang = os.environ.get(v, "").split(":")[0]
        if lang:
            lang = lang.split(".")[0].split("@")[0].replace("-", "_")
            return "" if lang in ("C", "POSIX", "en") or lang.startswith("en_") else lang
    return ""


class Words:
    """Takumi's own words in the person's language: the English sentence is the key of the catalogue lib/words.sh names,
    read once. A sentence it lacks stays English. {name} is filled from name=value."""

    def __init__(self):
        self.book = None if language() else {}

    @staticmethod
    def fill(s: str, kw: dict) -> str:
        return re.sub(r"\{(\w+)\}", lambda m: str(kw.get(m.group(1), m.group(0))), s)

    def read(self) -> dict:
        if self.book is None:
            _, path = bridge("catalogue", timeout=20)
            try:
                with open(path.strip(), encoding="utf-8") as f:
                    self.book = json.load(f)
            except (OSError, ValueError):
                self.book = {}
        return self.book

    def __call__(self, sentence: str, **kw) -> str:
        there = self.read().get(sentence)
        return self.fill(there if isinstance(there, str) and there else sentence, kw)


_names: dict = {}


def app_name(app_id: str) -> str:
    """What an app is called: by its .desktop file, in the person's language, else made of its id: firefox -> Firefox,
    org.gnome.Geary -> Geary, org.telegram.desktop -> Telegram."""
    if not app_id:
        return ""
    if app_id not in _names:
        bits = [b for b in app_id.split(".") if b] or [app_id]
        last = bits[-2] if len(bits) > 2 and bits[-1].lower() in ("desktop", "app", "client", "linux") else bits[-1]
        _names[app_id] = _desktop_name(app_id) or last[:1].upper() + last[1:]
    return _names[app_id]


def _desktop_name(app_id: str) -> str:
    lang = language()
    home = os.environ.get("XDG_DATA_HOME") or os.path.join(os.path.expanduser("~"), ".local", "share")
    dirs = [home, *(os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")]
    if "/" in app_id:
        return ""
    for d in dirs:
        try:
            with open(os.path.join(d, "applications", app_id + ".desktop"), encoding="utf-8") as f:
                text = f.read(65536)
        except (OSError, UnicodeError):
            continue
        entry = text.split("[Desktop Entry]", 1)[-1].split("\n[", 1)[0]
        for key in (*("Name[%s]" % x for x in (lang, lang.split("_")[0]) if x), "Name"):
            m = re.search(r"^%s\s*=\s*(.+)$" % re.escape(key), entry, re.M)
            if m:
                return m.group(1).strip()[:60]
    return ""
