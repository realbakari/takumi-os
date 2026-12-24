#!/usr/bin/env python3
"""Hands' engine (docs/hands.md, "How it works"), run in the background by `takumi hands start`.

It reads instructions from the inbox, sends the engine (lib/hands/models.py) the conversation, what was said and
what it now sees (lib/hands/see.py), and does the acts that come back: a Takumi command (through lib/hands.sh, the
assistant's own checks and risk), a named part, the pointer and keys (lib/hands/act.py), a drawing, a question, or
a step taught (a ring and why, then it waits for the person's own press).
It talks to the shell through $XDG_RUNTIME_DIR/takumi/hands/:

  pid          this process                state.json   {rev, on, mode, step, engine, since, session, teaching}
  draw.json    {rev, items}: what the overlay draws, in logical pixels of the output named
  inbox        instructions, one a line, "<typed|voice-held|voice-free>\t<words>" (takumi hands tell, the Core);
               "go on" ends a pause
  ask.json     a question that waits on the person: {id, kind, question, detail, countdown, yes, no, …}
  answer       the Core's "<id> yes" or "<id> no"
  touched      the Core: a line "<epoch ms> …" each time the person moved the pointer or pressed a key
  own          act.py: a line "<epoch ms> <kind>" for each act Hands injected

What it will not do without the person is enforced here, not only asked of the model: an act whose target reads
as sending, posting, paying, buying, deleting, submitting or publishing waits on ask.json for a yes, however long
(only where hands.toml says confirm = "countdown" does it go on after three seconds), and runs only if what is
about to run is still what the person said yes to (a yes covers that one act); risk 1 and 2 commands ask; it never
types into a password or secret field; it never logs out, powers off, restarts, sleeps or locks (keys, parts,
commands or typed lines that would), and says so; it stops when the screen locks; it pauses when the person touches
the computer. Just before each act it checks that the target is still the one it planned on (see.recheck(), see.glance()) and that keys go
only to the window that was in front when they were planned (see.focus_now(), before every batch); when not, it
does nothing and tells the model to look again. Every act is a line in the session's record (lib/hands/record.py),
which Earlier reads. Screenshots stay in memory.
"""
from __future__ import annotations

import collections
import contextlib
import glob
import hashlib
import json
import os
import re
import signal
import subprocess
import sys
import threading
import time
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import models  # noqa: E402
import record  # noqa: E402

HANDS_SH = os.path.join(os.path.dirname(HERE), "hands.sh")
IDLE = float(os.environ.get("TAKUMI_HANDS_IDLE", "600"))   # ten minutes with nothing said and nothing to do
COUNTDOWN = 3                # seconds before a held act goes on by itself, where the person chose the countdown
OWN_WINDOW = 400             # ms: a touch this close to one of Hands' own acts is Hands'
MAX_ROUNDS = 60              # rounds for one instruction before Hands checks with the person

# What reads as an act that cannot be taken back (docs/hands.md, "What it will not do without you").
IRREVERSIBLE = re.compile(r"\b(send|post|publish|pay|buy|purchase|place order|order now|check ?out|delete|erase|submit|"
                          r"transfer|donate|subscribe|confirm (?:purchase|payment|order))\b", re.I)
# A window where Ctrl+Enter, or a typed line that ends in Enter, sends.
COMPOSE = re.compile(r"compose|new message|reply|forward|mail|message|chat|thunderbird|evolution|geary|slack|discord|"
                     r"signal|telegram|element|teams|whatsapp|tweet|post", re.I)
SEND_KEYS = {"ctrl+return", "ctrl+enter", "ctrl+kp_enter", "super+return", "super+enter"}
# Fields Hands never types into: a password (AT-SPI's "password text"), a PIN, a card, a code.
SECRET = re.compile(r"pass ?(word|code|phrase)|\bpin\b|card|cvv|cvc|security code|one[- ]time|\botp\b|2fa|"
                    r"two[- ]factor|verification|\bcode\b|secret|token", re.I)
NOT_SECRET = re.compile(r"postal|post ?code|zip|country|area code|promo|coupon|discount|gift|source code|code block", re.I)
CARD_DIGITS = re.compile(r"^[\d \-]{13,23}$")
ASKS = 3                     # times a held act is put to the person again when the screen changed it after a yes

# Ending the person's session (docs/hands.md, "What it will not do without you"): never done, never asked.
# A part's name that reads so anywhere, and a name that is only such a word, in the system's own windows.
SESSION_ANYWHERE = re.compile(r"\b(shut\s*down|power\s*off|turn\s+off\s+(?:the\s+)?(?:computer|system|pc)|"
                              r"(?:restart|reboot)\s+(?:the\s+)?(?:computer|system|pc)|hibernate|lock\s+(?:the\s+)?screen|"
                              r"(?:log|sign)\s*out\s+of\s+(?:the\s+)?(?:session|computer)|end\s+(?:the\s+)?session|"
                              r"suspend\s+(?:the\s+)?(?:computer|system|pc))\b", re.I)
SESSION_EXACT = re.compile(r"^\s*(log\s*out|log\s*off|sign\s*out|restart|reboot|suspend|sleep|lock|lock\s+screen|power|"
                           r"power\s+off|shut\s*down|hibernate|quit\s+niri|exit\s+session|end\s+session)(\s+now)?\s*(…|\.\.\.)?\s*$", re.I)
SYSTEM_APPS = re.compile(r"^(org\.quickshell|quickshell|qs|takumi[\w.-]*|org\.takumi[\w.-]*|wlogout|wleave|nwg-bar|"
                         r"gnome-session[\w.-]*|org\.gnome\.(?:Shell|SessionManager|Settings|ControlCenter)[\w.-]*|"
                         r"gnome-control-center|lxqt-leave|xfce4-session[\w.-]*|ksmserver[\w.-]*|systemsettings|"
                         r"org\.kde\.(?:ksmserver|systemsettings|plasmashell)[\w.-]*)$", re.I)
SYSTEM_TITLE = re.compile(r"\b(power|session|shut\s*down|log\s*out)\b", re.I)
MENUS = {"menu", "menu item", "push button menu", "check menu item", "radio menu item"}
# A line that, run, ends the session: typed into a terminal, filled into a field, or spawned by a niri bind.
SESSION_SHELL = re.compile(
    r"^\s*(?:(?:sudo|doas|run0|exec|command)\s+(?:-\S+\s+)*)*"
    r"(?:(?:shutdown|reboot|poweroff|halt)\b"
    r"|systemctl\s+(?:-\S+\s+)*(?:poweroff|reboot|suspend|hibernate|hybrid-sleep|suspend-then-hibernate|halt|kexec|soft-reboot|sleep)\b"
    r"|loginctl\s+(?:-\S+\s+)*(?:lock-sessions?|terminate-(?:session|user|seat)|kill-(?:session|user))\b"
    r"|niri\s+msg\s+(?:-\S+\s+)*action\s+quit\b"
    r"|takumi\s+(?:power\s+(?:off|restart|logout|sleep|hibernate\s+now)|lock)\b"
    r"|(?:swaylock|hyprlock|gtklock|waylock)\b"
    r"|(?:pkill|killall)\s+(?:-\S+\s+)*(?:niri|takumi-session|quickshell)\b)", re.I | re.M)
# Takumi's commands that do (lib/intent.sh offers them as tools named <group>_<name>): power hibernate only with
# "now", power restart except when it only asks whether it can.
SESSION_TOOLS = re.compile(r"^(?:power_(?:logout|off|restart|sleep)|lock_main|session_[\w-]+|settings_erase)$")
# Keys: Takumi's own binds in config/niri/takumi/defaults.kdl (Mod+L locks, Mod+Shift+Ctrl+Q quits niri), the
# console's, and the power keys with any modifier; the home's own niri binds are read when Hands starts.
SESSION_CHORDS = {"super+l", "ctrl+shift+super+q", "ctrl+alt+delete", "ctrl+alt+kp_delete", "ctrl+alt+backspace"}
POWER_KEYS = {"xf86poweroff", "xf86powerdown", "xf86sleep", "xf86suspend", "xf86hibernate", "xf86logoff",
              "xf86screensaver", "xf86standby", "xf86shutdown"}
MODS = ("ctrl", "alt", "shift", "super", "altgr")
MOD_NAMES = {"ctrl": "ctrl", "control": "ctrl", "ctrl_l": "ctrl", "ctrl_r": "ctrl", "control_l": "ctrl", "control_r": "ctrl",
             "shift": "shift", "shift_l": "shift", "shift_r": "shift", "alt": "alt", "alt_l": "alt", "alt_r": "alt",
             "option": "alt", "altgr": "altgr", "iso_level3_shift": "altgr", "super": "super", "super_l": "super",
             "super_r": "super", "logo": "super", "meta": "super", "win": "super", "cmd": "super", "mod4": "super",
             "mod": "super"}
KEY_NAMES = {"del": "delete", "esc": "escape", "enter": "return", "kp_enter": "return", "back_space": "backspace"}
BIND = re.compile(r"^\s*([A-Za-z0-9_]+(?:\+[A-Za-z0-9_]+)*)(?:\s[^{}]*)?\{\s*(.*?)\s*\}")


def chords(combo: str) -> list:
    """"Super+Shift+Ctrl+Q" or "ctrl+alt+Del" as one spelling each ("ctrl+shift+super+q"), chord by chord; niri's
    Mod is Super, as in a session on its own screen."""
    out = []
    for chord in str(combo).split():
        if chord.endswith("++"):
            chord = chord[:-2] + "+plus"
        bits = [b for b in chord.split("+") if b] or ["plus"]
        *mods, key = bits
        held = {MOD_NAMES.get(m.lower(), m.lower()) for m in mods}
        key = KEY_NAMES.get(key.lower(), key.lower())
        if key in MOD_NAMES and not mods:
            held, key = {MOD_NAMES[key]}, ""
        names = [m for m in MODS if m in held] + sorted(held - set(MODS))
        out.append("+".join(names + ([key] if key else [])))
    return out


def niri_session_binds(home: str) -> set:
    """The chords the home's niri config binds to ending the session: quit, or a spawn of a line SESSION_SHELL
    reads as logging out, locking, sleeping or turning the computer off."""
    base = os.path.join(home, ".config", "niri")
    found = set()
    for path in [os.path.join(base, "config.kdl")] + sorted(glob.glob(os.path.join(base, "takumi", "*.kdl"))):
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except OSError:
            continue
        for line in text.splitlines():
            m = BIND.match(re.sub(r"^\s*//.*", "", line))
            if not m:
                continue
            action = m.group(2)
            spawn = re.match(r"spawn(?:-sh)?\s+(.*)", action)
            line_run = " ".join(re.findall(r'"((?:[^"\\]|\\.)*)"', spawn.group(1))) if spawn else ""
            if re.match(r"quit\b", action) or (line_run and SESSION_SHELL.search(line_run)):
                found.update(chords(m.group(1)))
    return found


def digest(text) -> str:
    """What a yes was given to, for text: a short hash, so the words themselves are kept nowhere new."""
    return hashlib.sha256(str(text if text is not None else "").encode("utf-8")).hexdigest()[:16]


def fp(*bits) -> str:
    """An act as it is about to run, in one comparable line."""
    return json.dumps(bits, ensure_ascii=False, sort_keys=True)


def win_at(windows, gx, gy):
    """The window under a point, of niri's list: the focused one when several are, else the smallest (a floating
    window over the tiles)."""
    best = None
    for w in windows or []:
        x, y, ww, hh = (w.get(k) for k in ("x", "y", "w", "h"))
        if None in (x, y, ww, hh) or not (x <= gx <= x + ww and y <= gy <= y + hh):
            continue
        key = (not w.get("focused"), ww * hh)
        if best is None or key < best[0]:
            best = (key, w)
    return best[1] if best else None


def same_window(a, b, near: int = 2) -> bool:
    if a is None or b is None:
        return a is None and b is None
    return a.get("id") == b.get("id") and all(abs((a.get(k) or 0) - (b.get(k) or 0)) <= near for k in ("x", "y", "w", "h"))


def focused_of(windows):
    return next((w for w in windows or [] if w.get("focused")), None)


def contains(p, gx, gy) -> bool:
    x, y, w, h = (p.get(k, 0) or 0 for k in ("x", "y", "w", "h"))
    return x <= gx <= x + w and y <= gy <= y + h


# How a line of the inbox came, as the model is told it.
HOW = {"typed": "typed", "voice-held": "said, holding the talk key", "voice-free": "heard while listening freely"}
GO_ON = {"go on", "go", "carry on", "continue", "go ahead", "resume", "keep going"}


class TookOver(Exception):
    """Raised from act.py's on_act, before anything is sent, when the person touched the computer mid-act."""


class FocusMoved(Exception):
    """Raised from act.py's on_act, before a batch of keys or text is sent, when the window in front is no longer
    the one that was in front when the act was planned (or niri could not say)."""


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


def is_go(line: str) -> bool:
    return re.sub(r"[^a-z ]", "", line.lower()).strip() in GO_ON


def bridge(*args: str, stdin: str | None = None, timeout: float = 180) -> tuple[int, str]:
    """lib/hands.sh's hands_bridge: what the assistant already does in bash."""
    try:
        p = subprocess.run(["bash", "-c", '. "$0"; hands_bridge "$@"', HANDS_SH, *args], input=stdin,
                           capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""


def conf_get(key: str, default: str = "") -> str:
    path = os.path.join(os.path.expanduser("~"), ".config", "takumi", "hands.toml")
    value = ""
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                m = re.match(r'^\s*%s\s*=\s*"([^"]*)"' % re.escape(key), line)
                if m:
                    value = m.group(1)
    except OSError:
        pass
    return value or default


class Words:
    """Takumi's own words in the person's language (lib/words.sh), each sentence looked up once."""

    def __init__(self):
        lang = ""
        for v in ("TAKUMI_LANGUAGE", "LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
            lang = os.environ.get(v, "").split(":")[0]
            if lang:
                break
        lang = lang.split(".")[0]
        self.english = lang in ("", "C", "POSIX") or lang == "en" or lang.startswith("en_")
        self.cache: dict = {}

    @staticmethod
    def fill(s: str, kw: dict) -> str:
        for k, v in kw.items():
            s = s.replace("{%s}" % k, str(v))
        return s

    def __call__(self, sentence: str, **kw) -> str:
        if self.english:
            return self.fill(sentence, kw)
        key = (sentence, tuple(sorted((k, str(v)) for k, v in kw.items())))
        if key not in self.cache:
            rc, out = bridge("words", sentence, *["%s=%s" % (k, v) for k, v in kw.items()], timeout=10)
            self.cache[key] = out.rstrip("\n") if rc == 0 and out.strip() else self.fill(sentence, kw)
        return self.cache[key]


def app_name(app_id: str) -> str:
    """firefox → Firefox, org.gnome.Geary → Geary."""
    if not app_id:
        return ""
    last = app_id.split(".")[-1] if "." in app_id else app_id
    return last[:1].upper() + last[1:]


class Engine:
    def __init__(self, adapter, see, act, engine_name: str = "", model: str = "", idle: float = IDLE):
        self.dir = run_dir()
        os.makedirs(self.dir, mode=0o700, exist_ok=True)
        self.adapter = adapter
        self.see = see
        self.say = Words()
        self.engine_name = engine_name
        self.model = model
        self.idle = idle
        self.speed = conf_get("speed", "normal")
        self.hands = act.Hands(speed=self.speed, on_act=self._on_act)
        self.rec = record.Record()
        self.lock = threading.RLock()
        self.rev_state = 0
        self.rev_draw = 0
        self.items: "collections.OrderedDict[str, dict]" = collections.OrderedDict()
        self.n_drawn = 0
        self.pos = {"inbox": 0, "touched": 0, "own": 0}
        self.queued = []
        self.own_times: collections.deque = collections.deque(maxlen=400)
        self.pending_touch: list = []
        self.since_ms = now_ms()
        self.stopping = False
        self.stop_why = ""
        self.look: dict = {}
        self.origin = (0, 0)
        self.scale = 1.0
        self.output = ""
        self.mode = "listening"
        self.step = ""
        self.started = int(time.time())
        self.question_prefix = "q%d-" % time.time_ns()
        self.qn = 0
        self.blind = False   # True while a secret question is open: no screenshot, no parts read
        self.last_round = None
        self.last_heard = time.time()
        self.lock_seen = 0.0
        self.locked_now = False
        self.pressing = False
        self.touch_seen = 0.0
        self.unavailable_said = False
        self.pointer_at = None
        self.manifest_path = os.path.join(self.dir, "manifest.json")
        self.manifest: dict = {}
        self.pinned = None        # (window id,) the keys of the act under way may go to; None outside an act
        self.batches = 0          # batches of keys or text the act under way has sent
        self.approval = None      # {"q", "what"}: the one act the person just said yes to, until it runs
        self.checked: dict = {}   # what go_ahead() last found the act to be, just before it ran
        self.session_keys = SESSION_CHORDS | niri_session_binds(os.path.expanduser("~"))

    # --- Files the shell reads ---

    def path(self, name: str) -> str:
        return os.path.join(self.dir, name)

    def set_state(self, mode: str | None = None, step: str | None = None, on: bool = True, *, teaching=False) -> None:
        with self.lock:
            if mode is not None:
                self.mode = mode
            if step is not None:
                self.step = step[:200]
            self.rev_state += 1
            write_atomic(self.path("state.json"), json.dumps(
                {"rev": self.rev_state, "on": on, "mode": self.mode, "step": self.step, "engine": self.engine_name,
                 "since": self.started, "session": str(os.getpid()), "teaching": teaching}, ensure_ascii=False))

    def write_draw(self) -> None:
        with self.lock:
            self.rev_draw += 1
            write_atomic(self.path("draw.json"), json.dumps({"rev": self.rev_draw, "items": list(self.items.values())}, ensure_ascii=False))

    def draw(self, item: dict) -> str:
        with self.lock:
            if not item.get("id"):
                self.n_drawn += 1
                item["id"] = "d%d" % self.n_drawn
            item.setdefault("output", self.output)
            self.items[item["id"]] = item
            self.write_draw()
            return item["id"]

    def show_words(self, text: str, *, ring: dict | None = None) -> None:
        text = text.strip()
        if not text:
            return
        color = conf_get("words", "ink")
        # Keep the pointer thread from publishing a new teaching target
        # with the preceding step's explanation. draw() commits both items.
        with self.lock:
            if ring is not None:
                self.items["t"] = {**ring, "id": "t", "output": self.output}
            self.draw({"id": "w", "kind": "words", "x": 0, "y": 0, "text": text[:400],
                       "color": color, "size": 18})
        self.rec.write(words=text)
        self.set_state(step=text.split("\n")[0][:120])

    def draw_pointer(self) -> None:
        try:
            gx, gy = self.hands.where()
        except Exception:
            return
        at = (int(round(gx - self.origin[0])), int(round(gy - self.origin[1])), self.pressing)
        with self.lock:
            if at == self.pointer_at:
                return
            self.pointer_at = at
            self.items["p"] = {"id": "p", "kind": "pointer", "output": self.output, "x": at[0], "y": at[1], "pressing": at[2]}
            self.write_draw()

    def _on_act(self, kind, detail=None) -> None:
        """act.py calls this before every injected act, each step of a travel too. Raising stops the act before
        anything is sent: a touch from the person stops Hands mid-travel (looked at every tenth of a second)."""
        if time.time() - self.touch_seen >= 0.1:
            self.touch_seen = time.time()
            if self.touched():
                raise TookOver()
        if kind in ("keys", "type") and self.pinned is not None:
            # Keys and text go only to the window that was in front when the act was planned: checked before
            # every batch, so focus moving mid-sequence stops the rest.
            now = self.focus_now()
            if now is None or now.get("id") != self.pinned[0]:
                raise FocusMoved()
            self.batches += 1
        if any(w in str(kind) for w in ("press", "click", "drag", "part")):
            self.pressing = True
        self.draw_pointer()

    @contextlib.contextmanager
    def acting(self):
        """Hands' pointer drawn where act.py says it is, while an act travels and presses."""
        done = threading.Event()

        def follow():
            while not done.is_set():
                self.draw_pointer()
                done.wait(0.04)

        t = threading.Thread(target=follow, daemon=True)
        t.start()
        try:
            yield
        finally:
            done.set()
            t.join(1)
            self.pressing = False
            self.draw_pointer()

    def read_lines(self, name: str) -> list:
        try:
            with open(self.path(name), "rb") as f:
                size = os.fstat(f.fileno()).st_size
                if size < self.pos[name]:
                    self.pos[name] = 0      # replaced: read it from the start
                f.seek(self.pos[name])
                data = f.read()
        except OSError:
            return []
        end = data.rfind(b"\n")
        if end < 0:
            return []
        self.pos[name] += end + 1
        return [l.strip() for l in data[:end].decode("utf-8", "replace").split("\n") if l.strip()]

    def read_inbox(self) -> list:
        """New inbox lines as (how it came, words): "<typed|voice-held|voice-free>\t<words>", or words alone (typed)."""
        out, self.queued = self.queued, []
        for line in self.read_lines("inbox"):
            how, sep, words = line.partition("\t")
            if not sep or how not in HOW:
                how, words = "typed", line
            if words.strip():
                out.append((how, words.strip()))
        if out:
            self.last_heard = time.time()
        return out

    def heard(self, lines: list) -> list:
        """What the person said, kept in the record and marked for the model with how it came; "go on" is no
        instruction."""
        out = []
        for how, words in lines:
            if is_go(words):
                continue
            self.rec.write(said=words, came=how)
            out.append("(%s) %s" % (HOW[how], words))
        return out

    @staticmethod
    def _ms(line: str):
        try:
            v = float(line.split()[0])
        except (ValueError, IndexError):
            return None
        return int(v if v > 1e11 else v * 1000)

    def touched(self) -> bool:
        """The person moved the pointer or pressed a key since the last act, and it was not one of Hands' own."""
        for l in self.read_lines("own"):
            t = self._ms(l)
            if t is not None:
                self.own_times.append(t)
        for l in self.read_lines("touched"):
            t = self._ms(l)
            if t is not None and t > self.since_ms:
                self.pending_touch.append(t)
        while self.pending_touch:
            t = self.pending_touch[0]
            if any(abs(t - o) <= OWN_WINDOW for o in self.own_times):
                self.pending_touch.pop(0)
                continue
            if now_ms() - t > OWN_WINDOW:
                self.pending_touch = []
                return True
            time.sleep(0.05)   # Hands' own line may still be on its way
            for l in self.read_lines("own"):
                o = self._ms(l)
                if o is not None:
                    self.own_times.append(o)
        return False

    # --- Locked, stopped ---

    def locked(self) -> bool:
        if time.time() - self.lock_seen < 1:
            return self.locked_now
        self.lock_seen = time.time()
        locked = False
        try:   # Takumi's own Lock, as Earlier's recorder checks for it
            locked = subprocess.run(["pgrep", "-f", "shell/lock.qml"], capture_output=True, timeout=3).returncode == 0
        except (OSError, subprocess.TimeoutExpired):
            pass
        if not locked:
            try:
                p = subprocess.run(["loginctl", "show-session", os.environ.get("XDG_SESSION_ID") or "auto", "-p", "LockedHint", "--value"],
                                   capture_output=True, text=True, timeout=3)
                locked = p.stdout.strip() == "yes"
            except (OSError, subprocess.TimeoutExpired):
                pass
        self.locked_now = locked
        return locked

    def stop(self, why: str) -> None:
        if not self.stopping:
            self.stopping = True
            self.stop_why = why

    def finish(self) -> None:
        with self.lock:
            self.items.clear()
            self.write_draw()
        for f in ("ask.json", "manifest.json"):
            try:
                os.remove(self.path(f))
            except OSError:
                pass
        self.set_state("stopping", "", on=False)
        self.rec.write(end=self.stop_why or "stopped")
        try:
            if open(self.path("pid")).read().strip() == str(os.getpid()):
                os.remove(self.path("pid"))
        except OSError:
            pass

    # --- Seeing ---

    def look_now(self) -> dict:
        # While the person types a secret (a "secret" question open), Hands does not look: no screenshot, no parts.
        if self.blind:
            return {"text": "The screen is not looked at while the person types a password or code.", "png": None}
        try:
            look = self.see.look(None)
        except Exception as e:
            return {"text": "The screen could not be read (%s)." % e, "png": None}
        self.look = look or {}
        self.output = self.look.get("output", "") or self.output
        self.scale = float(self.look.get("scale") or 1.0) or 1.0
        ox, oy = self.look.get("x"), self.look.get("y")
        if ox is None or oy is None:
            ox = oy = 0
            try:
                for o in self.see.outputs():
                    if o.get("name") == self.output:
                        ox, oy = o.get("x", 0), o.get("y", 0)
            except Exception:
                pass
        self.origin = (ox, oy)
        return {"text": self.describe(), "png": self.look.get("png")}

    def to_global(self, x, y):
        return int(round(self.origin[0] + float(x) / self.scale)), int(round(self.origin[1] + float(y) / self.scale))

    def to_shot(self, gx, gy):
        return int(round((gx - self.origin[0]) * self.scale)), int(round((gy - self.origin[1]) * self.scale))

    def to_local(self, x, y):
        return int(round(float(x) / self.scale)), int(round(float(y) / self.scale))

    def parts(self) -> list:
        return [p for p in (self.look.get("parts") or []) if isinstance(p, dict)]

    def part(self, pid: str):
        return next((p for p in self.parts() if str(p.get("id")) == pid), None)

    def part_at(self, gx, gy):
        best = None
        for p in self.parts():
            if p.get("local_only"):
                continue
            x, y, w, h = (p.get(k, 0) or 0 for k in ("x", "y", "w", "h"))
            if x <= gx <= x + w and y <= gy <= y + h and (best is None or w * h < best["w"] * best["h"]):
                best = p
        return best

    def focused_part(self):
        return next((p for p in self.parts() if "focused" in (p.get("states") or [])), None)

    def app(self) -> str:
        f = self.look.get("focused") or {}
        return app_name(f.get("app_id", "")) or self.say("the window in front")

    @staticmethod
    def secret_part(p) -> bool:
        if not p:
            return False
        if str(p.get("role", "")).lower() == "password text" or "password" in (p.get("states") or []):
            return True
        name = str(p.get("name", ""))
        return bool(SECRET.search(name)) and not NOT_SECRET.search(name)

    def describe(self) -> str:
        look = self.look
        w, h = look.get("width", 0), look.get("height", 0)
        now = time.time()
        since = "" if self.last_round is None else "; %.1f s since the last round" % (now - self.last_round)
        self.last_round = now
        lines = ["Time: %s%s." % (time.strftime("%H:%M:%S, %A %d %B %Y", time.localtime(now)), since),
                 "Screen %s: the screenshot is %d×%d pixels; every x and y you give is in its pixels."
                 % (self.output or "?", round(w * self.scale), round(h * self.scale))]
        f = look.get("focused")
        if f:
            lines.append("In front: %s, “%s”." % (f.get("app_id", ""), f.get("title", "")))
        wins = [x for x in (look.get("windows") or []) if isinstance(x, dict)][:20]
        if wins:
            lines.append("Windows:")
            lines += ["- %s “%s”%s" % (x.get("app_id", ""), x.get("title", ""), " (in front)" if x.get("focused") else "") for x in wins]
        parts = self.parts()
        if parts:
            lines.append("Named parts of the window in front (press, fill or choose them by id):")
            for p in parts:
                cx, cy = self.to_shot((p.get("x", 0) or 0) + (p.get("w", 0) or 0) / 2.0, (p.get("y", 0) or 0) + (p.get("h", 0) or 0) / 2.0)
                bits = "%s %s “%s”" % (p.get("id"), p.get("role", ""), p.get("name", ""))
                bits += " (use id, screen position unknown)" if p.get("local_only") else " at %d,%d" % (cx, cy)
                if p.get("states"):
                    bits += " [%s]" % ", ".join(p["states"])
                if p.get("text") and not self.secret_part(p):
                    bits += " holds “%s”" % str(p["text"])[:80]
                if self.secret_part(p):
                    bits += " (secret: never type into it)"
                lines.append(bits)
        else:
            lines.append("The window in front names none of its parts: use the pointer and keys.")
        return "\n".join(lines)

    # --- Asking the person ---

    def ask(self, kind: str, question: str, detail: str = "", yes: str = "", no: str = "", countdown: int = 0, **more) -> str:
        """ask.json, then the answer: yes, no, timeout (the countdown ran out) or stopped."""
        self.qn += 1
        qid = self.question_prefix + str(self.qn)
        # The Core shows these as written, so each is in the person's language here: a sentence of Takumi's own
        # through Words (already filled ones come back as they are), the model's own question as it asked it.
        q = {"id": qid, "kind": kind, "question": self.say(question), "detail": self.say(detail) if detail else "",
             "countdown": countdown, "yes": self.say(yes or "Yes"), "no": self.say(no or "Stop"), **more}
        question = q["question"]
        if kind == "secret":
            self.blind = True
        write_atomic(self.path("ask.json"), json.dumps(q, ensure_ascii=False))
        before = self.mode
        self.set_state("waiting", question)
        deadline = time.time() + countdown + 0.4 if countdown else None
        answer = "stopped"
        while True:
            if self.stopping:
                break
            if self.locked():
                self.stop("locked")
                break
            try:
                line = open(self.path("answer"), encoding="utf-8").read().split("\n")[0].split()
            except OSError:
                line = []
            if len(line) >= 2 and line[0] == qid and line[1] in ("yes", "no"):
                answer = line[1]
                break
            if deadline and time.time() >= deadline:
                answer = "timeout"
                break
            time.sleep(0.05)
        try:
            os.remove(self.path("ask.json"))
        except OSError:
            pass
        self.blind = False
        self.rec.write(asked=question, why=kind, answer=answer)
        self.set_state(before if before != "waiting" else "working")
        # What the person did while answering (a key in the Core) is not a touch that pauses Hands.
        self.since_ms = now_ms()
        self.pending_touch = []
        return answer

    def hold(self, act, name: str, where=None, question: str = "", what=None) -> dict | None:
        """An act that cannot be taken back waits on the person, with Hands' pointer on its target. None: go on,
        with the yes kept for exactly `what` (fp()), to be spent by that act alone."""
        self.approval = None
        if where is not None:
            with self.acting():
                self.hands.move(*where)
        countdown = COUNTDOWN if conf_get("confirm") == "countdown" else 0   # anything else waits for the yes
        f = self.look.get("focused") or {}
        detail = " · ".join(x for x in (f.get("title", ""), self.app()) if x)
        answer = self.ask("irreversible", question or self.say("Press {name} in {app}?", name=name, app=self.app()), detail,
                          yes=self.say("{name} now", name=name), no=self.say("Stop"), countdown=countdown, undo="never")
        if answer in ("yes", "timeout"):
            self.approval = {"q": self.question_prefix + str(self.qn), "what": what}
            return None
        if answer == "no":
            return self.result(act, "The person said no: it was not done. Do not try it again unless they ask.", no=True)
        return self.result(act, "Not done: Hands was stopped.", error=True)

    def spend(self, what) -> bool:
        """The yes kept by hold(), spent: True only when the act about to run is the one it was given to. Either
        way it is gone, so it never covers a later act."""
        ok = self.approval is not None and self.approval.get("what") == what
        self.approval = None
        return ok

    def go_ahead(self, act, check, held: bool):
        """Just before an act. check() says how the act would run now: {"why": "" when its target is still the one
        planned on, "text": why not, for the model, "fp": the act as it would run, "name", "where", "question"}.
        When it is not, nothing is done and the model is told to look again. When the act is held, the person is
        asked, and it runs only if what is about to run is what they said yes to; when the screen turned it into
        another (a renamed button) they are asked again about that one. -> None to go on, else the result."""
        c = self.checked = check()
        if c.get("why"):
            return self.stale(act, c.get("text", ""))
        if not held:
            return None
        for _ in range(ASKS):
            if self.ends_session(c.get("name", "")):
                return self.refuse_session(act, c.get("name", ""))
            stop = self.hold(act, c.get("name", ""), c.get("where"), c.get("question", ""), what=c.get("fp"))
            if stop:
                return stop
            c = self.checked = check()
            if c.get("why") not in ("", None, "changed"):
                self.approval = None
                return self.stale(act, c.get("text", "") + " The person's yes was for what was there before.")
            if self.spend(c.get("fp")):
                return None
        return self.stale(act, "The screen kept changing while the person was asked.")

    def stale(self, act, text: str) -> dict:
        return self.result(act, ("Not done: %s Nothing was done. Plan again from the new screenshot and parts." % text.strip()).replace("  ", " "),
                           error=True, stale=True)

    # --- Just before an act: is it still what was planned? ---

    def glance(self):
        """niri's windows now, without a picture; None when they could not be read."""
        fn = getattr(self.see, "glance", None)
        if fn is None:
            return {"windows": self.look.get("windows") or []}
        try:
            return fn()
        except Exception:
            return None

    def focus_now(self):
        fn = getattr(self.see, "focus_now", None)
        if fn is None:
            return {"id": self.planned_focus()}
        try:
            return fn()
        except Exception:
            return None

    def planned_focus(self):
        """The window that was in front in the look the model acted on."""
        f = self.look.get("focused") or {}
        if "id" in f:
            return f.get("id")
        w = focused_of(self.look.get("windows"))
        return w.get("id") if w else None

    def window_moved(self, g) -> str:
        if g is None:
            return "the windows could not be read just before acting."
        then, now = focused_of(self.look.get("windows")), focused_of(g.get("windows"))
        if not same_window(then, now):
            if now is not None and (then or {}).get("id") == now.get("id"):
                return "the window in front moved or changed size since the look."
            return "the window in front changed since the look (now %s)." % (
                "“%s”" % now.get("title", "") if now else "none")
        return ""

    def point_moved(self, g, gx, gy) -> str:
        why = self.window_moved(g)
        if why:
            return why
        if not same_window(win_at(self.look.get("windows"), gx, gy), win_at(g.get("windows"), gx, gy)):
            return "the window under that point changed since the look."
        return ""

    def recheck(self, p) -> dict:
        fn = getattr(self.see, "recheck", None)
        if fn is None or p is None:
            return {"why": "", "part": p}
        try:
            return fn(str(p.get("id")))
        except Exception:
            return {"why": "unchecked", "part": None}

    @staticmethod
    def part_why(why: str, p: dict, fresh) -> str:
        pid, name = p.get("id"), p.get("name", "") or p.get("id")
        fresh = fresh or {}
        return {"gone": "part %s (%s) is no longer on the screen." % (pid, name),
                "hidden": "part %s (%s) is no longer showing." % (pid, name),
                "disabled": "part %s (%s) can no longer be pressed." % (pid, name),
                "changed": "part %s is now a %s named “%s”, not the “%s” planned on." % (pid, fresh.get("role", ""), fresh.get("name", ""), name),
                "moved": "part %s (%s) moved since the look." % (pid, name),
                "unchecked": "part %s (%s) could not be checked just before acting." % (pid, name)}.get(why, "")

    # --- Never the end of the session ---

    def system_ui(self) -> bool:
        f = self.look.get("focused") or {}
        return bool(SYSTEM_APPS.match(f.get("app_id", "") or "") or SYSTEM_TITLE.search(f.get("title", "") or ""))

    def ends_session(self, name) -> bool:
        """A part's name that reads as logging out, powering off, restarting, sleeping or locking: anywhere when it
        says so in full ("Shut Down…", "Lock Screen"), in the system's own windows when it is only the word."""
        name = str(name or "").strip()
        return bool(name) and bool(SESSION_ANYWHERE.search(name) or (SESSION_EXACT.match(name) and self.system_ui()))

    def ends_session_keys(self, combo: str) -> bool:
        return any(c in self.session_keys or c.split("+")[-1] in POWER_KEYS for c in chords(combo))

    @staticmethod
    def ends_session_tool(name: str, args) -> bool:
        args = [str(a) for a in (args or []) if isinstance(a, (str, int, float))]
        if name == "power_hibernate":
            return "now" in args
        if name == "power_restart" and args == ["--can-firmware"]:
            return False
        return bool(SESSION_TOOLS.match(name))

    def refuse_session(self, act, what: str) -> dict:
        """Refused at once, with no question: the person is told in words, the model that it was not done."""
        self.show_words(self.say("Hands does not end your session; do that yourself."))
        self.rec.write(refused=str(what)[:120], why="session")
        return self.result(act, "Refused, nothing done: %s would end the person's session (log out, power off, restart, "
                                "sleep or lock). Hands never does that, in any way; the person was told to do it "
                                "themselves. Do not try it another way." % what, error=True, refused=True)

    def refuse_secret(self, act, field: str) -> dict:
        answer = self.ask("secret", self.say("Type your {field} yourself", field=field or self.say("password")),
                          self.app(), yes=self.say("Done"), no=self.say("Stop"), countdown=0)
        if answer == "yes":
            return self.result(act, "Hands never types passwords, card numbers or codes. The person typed it themselves; go on.")
        return self.result(act, "Hands never types passwords, card numbers or codes, and the person did not type it. Stop and ask what to do.", no=True)

    # --- Doing ---

    @staticmethod
    def result(act, text: str = "", error: bool = False, image=None, **more) -> dict:
        r = {"id": act["id"], "text": text, "error": error, "image": image, **more}
        if act.get("toolset"):
            r["toolset"] = True
        if act.get("call"):
            r["call"] = act["call"]
        return r

    def working(self, step: str) -> None:
        self.set_state("working", step)

    def do(self, act: dict) -> dict:
        k = act.get("kind")
        # Keys this act sends go only to the window in front in the look it was planned on.
        self.pinned = (self.planned_focus(),) if k in ("computer", "part") else None
        self.batches, self.approval = 0, None
        try:
            if k == "computer":
                return self.do_computer(act)
            if k == "part":
                return self.do_part(act)
            if k == "draw":
                return self.do_draw(act)
            if k == "ask":
                q = str(act["input"].get("question", "")).strip()
                self.show_words(q)
                return self.result(act, "Asked. Their answer comes next.", asked=True)
            if k == "takumi":
                return self.do_takumi(act)
            if k == "teach":
                return self.do_teach(act)
        except TookOver:
            return self.result(act, "Not done: the person took over in the middle of it. Plan again from the new screenshot and parts.",
                               error=True, took_over=True)
        except FocusMoved:
            sent = " %d batch%s of it had gone out before; nothing more was sent." % (self.batches, "" if self.batches == 1 else "es") \
                if self.batches else " Nothing of it was sent."
            return self.result(act, "Not done: the window in front changed before the keys were sent, so they would have "
                                    "gone to another window.%s Plan again from the new screenshot and parts." % sent, error=True, stale=True)
        except Exception as e:  # an act that breaks is told to the model, never the end of Hands
            if type(e).__name__ == "Unavailable":   # act.Unavailable: no pointer device here, no wtype
                if not self.unavailable_said:
                    self.unavailable_said = True
                    self.show_words(self.say("{why}. Hands carries on with the apps' named parts and keys.", why=str(e).rstrip(".")))
                return self.result(act, "%s. Use the named parts (part_press, part_fill, part_choose) and keys instead." % str(e).rstrip("."), error=True)
            traceback.print_exc()
            return self.result(act, "It did not work: %s" % e, error=True)
        finally:
            self.pinned, self.approval = None, None
        return self.result(act, "There is no such tool.", error=True)

    def do_computer(self, act: dict) -> dict:
        n, i = act["name"], act.get("input") or {}
        app = self.app()
        if n == "screenshot":
            seen = self.look_now()
            return self.result(act, seen["text"], image=seen["png"])
        if n == "cursor":
            x, y = self.to_shot(*self.hands.where())
            return self.result(act, "X=%d, Y=%d" % (x, y))
        if n == "wait":
            asked = float(i.get("seconds", 1) or 1)
            end = time.time() + min(asked, 10)
            while time.time() < end and not self.stopping:
                time.sleep(0.05)
            return self.result(act, "OK" if asked <= 10 else "Waited 10 seconds, the most in one go. Wait again if it needs longer.")
        if n == "unsupported":
            return self.result(act, "Hands cannot do %s; use another action." % i.get("member", "that"), error=True)
        have_xy = i.get("x") is not None and i.get("y") is not None
        gx, gy = self.to_global(i["x"], i["y"]) if have_xy else self.hands.where()
        note = " Modifier keys were not held: Hands cannot hold them during a press." if i.get("mods") else ""
        if n == "click":
            target = self.part_at(gx, gy)
            name = str((target or {}).get("name", ""))
            if self.ends_session(name):
                return self.refuse_session(act, name)
            button, count = i.get("button", "left"), int(i.get("count", 1))

            def check():
                g = self.glance()
                why = self.point_moved(g, gx, gy)
                if why:
                    return {"why": "window", "text": why}
                fresh, code = target, ""
                if target is not None:   # the named part under the point, still there and still under it
                    r = self.recheck(target)
                    code, fresh = r.get("why", ""), r.get("part") or target
                    if code in ("", "changed") and not contains(fresh, gx, gy):
                        code = "moved"
                under = win_at(g.get("windows"), gx, gy) or {}
                now = str((fresh or {}).get("name", ""))
                return {"why": code, "text": self.part_why(code, target or {}, fresh), "name": now or name, "where": (gx, gy),
                        "fp": fp("click", under.get("id"), gx, gy, button, count, (fresh or {}).get("role", ""), now)}
            stop = self.go_ahead(act, check, bool(name and IRREVERSIBLE.search(name)))
            if stop:
                return stop
            name = str(self.checked.get("name") or name) if target is not None else name   # renamed and asked again
            self.working(self.say("Pressing {name}", name=name) if name else self.say("Pressing in {app}", app=app))
            with self.acting():
                if have_xy:
                    self.hands.press(gx, gy, button=i.get("button", "left"), count=int(i.get("count", 1)))
                else:
                    self.hands.press(button=i.get("button", "left"), count=int(i.get("count", 1)))
            sx, sy = self.to_shot(gx, gy)
            self.rec.act("Hands pressed %s in %s" % (name, app) if name else "Hands clicked at %d, %d in %s" % (sx, sy, app),
                         "pointer", app, name)
            return self.result(act, "OK" + note)
        if n == "move":
            with self.acting():
                self.hands.move(gx, gy)
            return self.result(act, "OK")
        if n == "drag":
            path = [p for p in i.get("path") or [] if isinstance(p, (list, tuple)) and len(p) == 2]
            if len(path) < 2:
                return self.result(act, "A drag needs where it starts and where it ends.", error=True)
            (x1, y1), (x2, y2) = self.to_global(*path[0]), self.to_global(*path[-1])
            g = self.glance()
            why = self.point_moved(g, x1, y1) or self.point_moved(g, x2, y2)
            if why:
                return self.stale(act, why)
            self.working(self.say("Dragging in {app}", app=app))
            with self.acting():
                self.hands.drag(x1, y1, x2, y2)
            self.rec.act("Hands dragged in %s" % app, "pointer", app)
            return self.result(act, "OK" + note)
        if n == "scroll":
            with self.acting():
                if have_xy:
                    self.hands.move(gx, gy)
                self.hands.scroll(int(i.get("dx", 0)), int(i.get("dy", 0)))
            self.rec.act("Hands scrolled in %s" % app, "pointer", app)
            return self.result(act, "OK" + note)
        if n == "keys":
            combo = str(i.get("combo", "")).strip()
            if not combo:
                return self.result(act, "Which keys?", error=True)
            if self.ends_session_keys(combo):
                return self.refuse_session(act, combo)
            repeat = max(1, min(int(i.get("repeat", 1) or 1), 50))
            low = combo.lower().replace(" ", "")
            focus = self.focused_part()
            f = self.look.get("focused") or {}
            window = "%s %s" % (f.get("app_id", ""), f.get("title", ""))
            held, name, question = False, combo, ""
            if low in SEND_KEYS and (COMPOSE.search(window) or (focus and IRREVERSIBLE.search(str(focus.get("name", ""))))):
                held, question = True, self.say("Press {keys} in {app}? It sends.", keys=combo, app=app)
            elif low in ("return", "enter", "kp_enter", "space") and focus and IRREVERSIBLE.search(str(focus.get("name", ""))):
                held, name = True, str(focus.get("name"))
            if held:
                stop = self.go_ahead(act, lambda: self.check_focus(fp("keys", combo, repeat, self.planned_focus()), name, question), True)
                if stop:
                    return stop
            self.working(self.say("Pressing {keys}", keys=combo))
            with self.acting():   # one sequence, sent in batches: the window in front is checked before each
                self.hands.keys(" ".join([combo] * repeat))
            self.rec.act("Hands pressed %s in %s" % (combo, app), "keys", app, combo)
            return self.result(act, "OK")
        if n == "type":
            text = str(i.get("text", ""))
            focus = self.focused_part()
            if self.secret_part(focus) or CARD_DIGITS.match(text.strip()) and sum(c.isdigit() for c in text) >= 13:
                return self.refuse_secret(act, str((focus or {}).get("name", "")))
            if SESSION_SHELL.search(text):
                return self.refuse_session(act, "typing “%s”" % SESSION_SHELL.search(text).group(0).strip())
            f = self.look.get("focused") or {}
            if text.endswith("\n") and COMPOSE.search("%s %s" % (f.get("app_id", ""), f.get("title", ""))):
                stop = self.go_ahead(act, lambda: self.check_focus(fp("type", digest(text), self.planned_focus()), self.say("Enter"),
                                                                   self.say("Type and send it in {app}?", app=app)), True)
                if stop:
                    return stop
            where = str((focus or {}).get("name", ""))
            self.working(self.say("Typing in {app}", app=app))
            with self.acting():
                self.hands.type_text(text)
            short = text if len(text) <= 60 else text[:59] + "…"
            self.rec.act("Hands typed “%s”%s in %s" % (short.replace("\n", " "), " into " + where if where else "", app), "type", app, where)
            return self.result(act, "OK")
        return self.result(act, "Hands cannot do %s." % n, error=True)

    def check_focus(self, what: str, name: str, question: str = "") -> dict:
        """For keys and text: still the window in front that was in front when they were planned."""
        now = self.focus_now()
        if now is None or now.get("id") != self.planned_focus():
            return {"why": "window", "text": "the window in front changed since the look."}
        return {"why": "", "fp": what, "name": name, "question": question}

    def do_part(self, act: dict) -> dict:
        how = act["name"]
        pid = str(act["input"].get("part", ""))
        text = act["input"].get("text")
        p = self.part(pid)
        if not p:
            return self.result(act, "There is no part %s on the screen now. Use an id from the new list of parts." % pid, error=True)
        name = str(p.get("name", "")) or pid
        app = self.app()
        held = False
        if how == "fill":
            if self.secret_part(p) or (text and CARD_DIGITS.match(str(text).strip()) and sum(c.isdigit() for c in str(text)) >= 13):
                return self.refuse_secret(act, name)
            if text and SESSION_SHELL.search(str(text)):
                return self.refuse_session(act, "filling in “%s”" % SESSION_SHELL.search(str(text)).group(0).strip())
        elif how in ("press", "choose"):
            # A combo box's choice is a setting ("Sleep" when the lid closes); a menu's is an act.
            if self.ends_session(name if how == "press" else "") or \
                    (how == "choose" and str(p.get("role", "")) in MENUS and self.ends_session(text)):
                return self.refuse_session(act, name if how == "press" else str(text))
            reads = name if how == "press" else "%s %s" % (name, text or "")
            held = bool(IRREVERSIBLE.search(reads))

        def check():
            g = self.glance()
            why = self.window_moved(g)
            if why:
                return {"why": "window", "text": why}
            r = self.recheck(p)
            fresh = r.get("part") or p
            now = str(fresh.get("name", "")) or pid
            centre = (int((fresh.get("x", 0) or 0) + (fresh.get("w", 0) or 0) / 2), int((fresh.get("y", 0) or 0) + (fresh.get("h", 0) or 0) / 2))
            return {"why": r.get("why", ""), "text": self.part_why(r.get("why", ""), p, fresh),
                    "where": None if p.get("local_only") else centre,
                    "name": now if how == "press" else str(text or now),
                    "fp": fp("part", how, pid, fresh.get("role", ""), fresh.get("name", ""), digest(text))}
        stop = self.go_ahead(act, check, held)
        if stop:
            return stop
        if how == "press":
            name = str(self.checked.get("name") or name)   # renamed and asked again: the record says what it pressed
        self.working({"press": self.say("Pressing {name}", name=name), "fill": self.say("Typing into {name}", name=name),
                      "choose": self.say("Choosing {option}", option=text or "")}.get(how, name))
        with self.acting():   # act.py's part() takes its pointer there first, so the person can follow it
            ok = self.hands.part(pid, action=how, text=None if text is None else str(text))
        if not ok:
            return self.result(act, "Part %s (%s) could not be %s; try the pointer." % (pid, name, {"press": "pressed", "fill": "filled", "choose": "chosen"}.get(how, how)), error=True)
        if how == "press":
            self.rec.act("Hands pressed %s in %s" % (name, app), "part", app, name)
        elif how == "fill":
            short = str(text or "")
            short = short if len(short) <= 60 else short[:59] + "…"
            self.rec.act("Hands typed “%s” into %s in %s" % (short, name, app), "part", app, name)
        else:
            self.rec.act("Hands chose %s in %s in %s" % (text, name, app), "part", app, name)
        return self.result(act, "OK")

    def do_teach(self, act: dict) -> dict:
        """A step shown, not done: a ring where to press and why, then Hands waits for the person's press."""
        i = act.get("input") or {}
        why = str(i.get("why", "")).strip()
        if not why:
            return self.result(act, "Explain the step before showing the target.", error=True)
        p = self.part(str(i.get("part", ""))) if i.get("part") else None
        if p and p.get("local_only"):
            if i.get("x") is None or i.get("y") is None:
                return self.result(act, "Screen position unknown. Teach using the screenshot's x and y.", error=True)
            p = None
        if p:
            gx, gy = (p.get("x", 0) or 0) + (p.get("w", 0) or 0) / 2.0, (p.get("y", 0) or 0) + (p.get("h", 0) or 0) / 2.0
            x, y = int(round(gx - self.origin[0])), int(round(gy - self.origin[1]))
            r = int(max(p.get("w", 0) or 0, p.get("h", 0) or 0) / 2 + 10)
        elif i.get("x") is not None and i.get("y") is not None:
            x, y = self.to_local(i["x"], i["y"])
            r = 28
        else:
            return self.result(act, "Say where to press: a part's id, or x and y.", error=True)
        ring = {"id": "t", "kind": "ring", "x": x, "y": y, "r": max(16, r)}
        if p:
            ring["rx"] = max(16, round(p.get("w", 0) / 2) + 8)
            ring["ry"] = max(16, round(p.get("h", 0) / 2) + 8)
        # A press may land as soon as the ring appears, before any
        # supporting annotations have finished drawing.
        self.since_ms = now_ms()
        self.show_words(why, ring=ring)
        return self.result(act, "Shown; the person has not pressed it yet.", teach=True)

    def wait_for_press(self) -> tuple[list, bool]:
        """Wait for a press, new instructions or Next. Only a real press reports a click."""
        self.set_state("waiting", self.step, teaching=True)
        said, advance = [], False
        self.pending_touch = []
        pressed = 0.0
        while not self.stopping:
            if self.locked():
                self.stop("locked")
                break
            got = self.read_inbox()
            if got:
                said = self.heard(got)
                advance = not said   # heard() filters out "go on"
                break
            for line in self.read_lines("touched"):
                # An idle wake can arrive late from the previous working
                # state. Only a source that explicitly saw a press counts.
                if line.split()[1:2] != ["press"]:
                    continue
                t = self._ms(line)
                if t is not None and t > self.since_ms:
                    pressed = time.monotonic()
            if pressed and time.monotonic() - pressed > 0.8:
                break
            if not pressed and time.time() - self.last_heard > self.idle:
                self.stop("idle")
                break
            time.sleep(0.1)
        with self.lock:
            self.items.pop("t", None)
            self.items.pop("w", None)
            self.write_draw()
        self.since_ms = now_ms()
        if not self.stopping:
            self.set_state("working", self.say("Looking…"))
        return said, advance

    def do_draw(self, act: dict) -> dict:
        n, i = act["name"], act.get("input") or {}
        num = lambda k, d=0: float(i.get(k, d) or 0)  # noqa: E731
        if n == "words":
            x, y = (0, 0) if not num("x") and not num("y") else self.to_local(num("x"), num("y"))
            d = self.draw({"kind": "words", "x": x, "y": y, "text": str(i.get("text", ""))[:400],
                           "color": str(i.get("color") or conf_get("words", "ink")), "size": int(num("size", 18) or 18)})
            self.rec.write(words=str(i.get("text", "")))
        elif n == "label":
            x, y = self.to_local(num("x"), num("y"))
            d = self.draw({"kind": "label", "x": x, "y": y, "text": str(i.get("text", ""))[:120]})
        elif n == "ring":
            x, y = self.to_local(num("x"), num("y"))
            d = self.draw({"kind": "ring", "x": x, "y": y, "r": max(8, int(round(num("r", 24) / self.scale)))})
        elif n == "arrow":
            x, y = self.to_local(num("x"), num("y"))
            x2, y2 = self.to_local(num("x2"), num("y2"))
            d = self.draw({"kind": "arrow", "x": x, "y": y, "x2": x2, "y2": y2})
        elif n == "list":
            x, y = self.to_local(num("x"), num("y"))
            rows = [{"text": str(r)[:120], "done": False} for r in (i.get("rows") or [])][:12]
            d = self.draw({"id": "l", "kind": "list", "x": x, "y": y, "title": str(i.get("title", ""))[:80], "rows": rows})
        elif n == "sketch":
            strokes = []
            for st in (i.get("strokes") or [])[:40]:
                pts = [self.to_local(pt[0], pt[1]) for pt in (st or [])[:200] if isinstance(pt, (list, tuple)) and len(pt) >= 2]
                if len(pts) >= 2:
                    strokes.append([list(pt) for pt in pts])
            boxes = []
            for b in (i.get("boxes") or [])[:20]:
                if isinstance(b, dict):
                    x, y = self.to_local(b.get("x", 0) or 0, b.get("y", 0) or 0)
                    w, h = self.to_local(b.get("w", 0) or 0, b.get("h", 0) or 0)
                    boxes.append({"x": x, "y": y, "w": w, "h": h})
            if not strokes and not boxes:
                return self.result(act, "A sketch needs a stroke of two points or more, or a box.", error=True)
            color = i.get("color") if i.get("color") in ("accent", "ink") else "accent"
            d = self.draw({"kind": "sketch", "strokes": strokes, "boxes": boxes, "color": color})
        elif n == "tick":
            with self.lock:
                lst = self.items.get("l")
                row = int(num("row"))
                if not lst or not 0 <= row < len(lst["rows"]):
                    return self.result(act, "There is no such row to tick.", error=True)
                lst["rows"][row]["done"] = True
                self.write_draw()
            return self.result(act, "Ticked.")
        elif n == "clear":
            with self.lock:
                ids = [str(x) for x in (i.get("ids") or [])]
                for k in list(self.items):
                    if k != "p" and (not ids or k in ids):
                        del self.items[k]
                self.write_draw()
            return self.result(act, "Cleared.")
        else:
            return self.result(act, "There is no drawing called %s." % n, error=True)
        return self.result(act, "Drawn as %s." % d)

    def load_manifest(self) -> None:
        rc, out = bridge("manifest", timeout=60)
        try:
            entries = json.loads(out) if rc == 0 else []
        except ValueError:
            entries = []
        write_atomic(self.manifest_path, json.dumps(entries))
        self.manifest = {"%s_%s" % (e.get("group"), e.get("name")): e for e in entries if isinstance(e, dict)}
        if hasattr(self.adapter, "set_commands"):
            self.adapter.set_commands(self.manifest)

    def do_takumi(self, act: dict) -> dict:
        args = (act.get("input") or {}).get("args") if isinstance(act.get("input"), dict) else []
        if self.ends_session_tool(str(act.get("name", "")), args if isinstance(args, list) else []):
            return self.refuse_session(act, "takumi " + str(act.get("name", "")).replace("_main", "").replace("_", " ", 1)
                                       + "".join(" %s" % a for a in (args if isinstance(args, list) else [])))
        rc, out = bridge("check", act["name"], self.manifest_path, stdin=json.dumps(act.get("input") or {}))
        try:
            call = json.loads(out)
        except ValueError:
            return self.result(act, "There is no tool called %s." % act["name"], error=True)
        if call.get("why"):
            return self.result(act, call["why"], error=True)
        line, risk = call.get("line", ""), int(call.get("risk", 0))
        if risk >= 1:
            goes = call.get("goes") or {}
            answer = self.ask("risk", self.say("Run {line}?", line=line), call.get("summary", ""),
                              yes=self.say("Run"), no=self.say("Skip"), countdown=0, risk=risk,
                              undo=goes.get("how", ""), stays=goes.get("stays", ""), sudo=bool(call.get("sudo")))
            if answer != "yes":
                return self.result(act, "The person said no: %s was not run." % line)
            if call.get("interactive") or call.get("sudo"):
                bridge("terminal", stdin=json.dumps(call), timeout=10)
                self.rec.act("Hands opened %s in a terminal" % line, "command", "", line, ran=line)
                return self.result(act, "Opened in a terminal window, where it can ask the person what it needs.")
        self.working(self.say("Running {line}…", line=line))
        rc, out = bridge("run", self.manifest_path, stdin=json.dumps(call), timeout=150)
        try:
            res = json.loads(out)
        except ValueError:
            res = {"status": rc or 1, "out": "", "undo": "", "undo_argv": []}
        status, said = int(res.get("status", 1)), str(res.get("out", "")).strip()
        self.rec.act("Hands ran %s" % line, "command", "", line, ran=line, status=status,
                     undo=res.get("undo", ""), stays=res.get("stays", ""), undo_argv=res.get("undo_argv") or [])
        if status == 0:
            return self.result(act, said or "Done; it printed nothing.")
        if status == 124:
            return self.result(act, "It did not finish within two minutes and was stopped." + (" It said: " + said if said else ""), error=True)
        return self.result(act, "It did not work (exit status %d)." % status + (" It said: " + said if said else ""), error=True)

    # --- The loop ---

    def model_turn(self):
        """The engine's next turn, asked in a thread so that a stop or the lock is never kept waiting."""
        box: dict = {}

        def go():
            try:
                box["turn"] = self.adapter.turn()
            except Exception as e:
                box["error"] = e
                traceback.print_exc()

        t = threading.Thread(target=go, daemon=True)
        t.start()
        while t.is_alive():
            t.join(0.1)
            if not self.stopping and self.locked():
                self.stop("locked")
            if hasattr(self.adapter, "cancel"):
                # End a pending CLI turn as soon as the person redirects it. Leave their
                # words for the next work() call, which starts with a fresh screen.
                pending = self.read_inbox()
                if self.stopping or any(not is_go(words) for _, words in pending):
                    self.queued = pending
                    self.adapter.cancel()
                    t.join(1)
                    if t.is_alive():
                        self.stop("engine")
                    return None
            if self.stopping:
                return None
        turn = box.get("turn")
        if turn is None:
            self.show_words(self.say("The engine stopped answering. Say it again to try once more."))
            return None
        if turn.stop == "error":
            self.trouble(turn)
            return None
        if turn.stop == "refusal":
            self.show_words(self.say("{who} declined that.", who=self.who()))
            return None
        if turn.stop == "length":
            self.show_words(self.say("The answer was cut off, so nothing of it was done. Say it again, in fewer steps."))
            return None
        return turn

    def who(self) -> str:
        return {"anthropic": "Claude", "claude": "Claude Code", "codex": "Codex"}.get(self.engine_name, "OpenAI")

    def trouble(self, turn) -> None:
        if self.engine_name in ("claude", "codex"):
            self.show_words(self.say(turn.message, who=self.who()))
            return
        who = "Anthropic" if self.engine_name == "anthropic" else "OpenAI"
        s = turn.status
        if s == 0:
            self.show_words(self.say("Could not reach {who}. Check the internet connection.", who=who))
        elif s in (401, 403):
            self.show_words(self.say("{who} did not accept the key. Run takumi hands setup {engine}.", who=who, engine=self.engine_name or "anthropic"))
            self.stop("key")
        elif s == 404:
            self.show_words(self.say("{who} has no model {model} for this key.", who=who, model=self.model))
            self.stop("model")
        elif s == 429:
            self.show_words(self.say("{who} says too many requests for now, or the account is out of credit. Try again in a minute.", who=who))
        elif s >= 500:
            self.show_words(self.say("{who} is busy. Try again in a minute.", who=who))
        else:
            msg = (turn.message or "")[:200]
            self.show_words(self.say("{who} answered with an error: {message}", who=who, message=msg) if msg
                            else self.say("{who} answered with an error.", who=who))

    def do_acts(self, turn) -> tuple[list, list, bool]:
        results, said, asked, abort, taught = [], [], False, "", None
        # Inspect the whole turn first. A proposed press can come before
        # the instruction that tells the person to press it themselves.
        guide = next((i for i, a in enumerate(turn.acts) if a.get("kind") == "teach"), None)
        group_no = set()
        for i, act in enumerate(turn.acts):
            if turn.hook:
                turn.hook("before", i)
            if not abort:
                if self.stopping:
                    abort = "Not done: Hands was stopped."
                elif self.locked():
                    self.stop("locked")
                    abort = "Not done: the screen locked."
            if not abort and guide is not None and i != guide:
                annotation = act.get("kind") == "draw" and act.get("name") in ("arrow", "label", "list", "tick", "sketch")
                if not annotation:
                    results.append(self.result(act, "Not done: show just one step and let the person act.", error=True))
                    continue
            if not abort and not taught:
                # A new instruction while an act ran is read before the next one.
                new = self.heard(self.read_inbox())
                if new:
                    said += new
                    abort = "Not done: the person said something new first. Read it, then plan again from the new screenshot and parts."
            if not abort and not taught and self.touched():
                resumed = self.pause()
                said += resumed
                abort = "Not done: Hands was stopped." if self.stopping else \
                    "Not done: the person took over for a moment. Plan again from the new screenshot and parts."
            if not abort and act.get("call") in group_no:
                abort = "Not done: the person said no."
            if abort:
                results.append(self.result(act, abort, error=True))
                continue
            self.conf_speed_changed()
            if act.get("checks"):   # OpenAI's own safety checks, put to the person
                msg = "; ".join(str(c.get("message", "")) for c in act["checks"] if isinstance(c, dict))
                answer = self.ask("engine", msg or self.say("Go on with this?"), self.app(), yes=self.say("Go on"), no=self.say("Stop"))
                if answer != "yes":
                    group_no.add(act.get("call"))
                    results.append(self.result(act, "The person said no.", error=True, no=True))
                    abort = "Not done: the person said no."
                    continue
                act_ack = act["checks"]
            else:
                act_ack = None
            r = self.do(act)
            if act_ack:
                r["acknowledged"] = act_ack
            results.append(r)
            if turn.hook:
                turn.hook("after", i)
            if r.get("took_over"):
                said += self.pause()
                abort = "Not done: Hands was stopped." if self.stopping else \
                    "Not done: the person took over for a moment. Plan again from the new screenshot and parts."
                continue
            if r.get("asked"):
                asked = True
            if r.get("teach"):
                taught = r
            if r.get("refused"):
                abort = "Not done: an earlier step was refused."
            elif r.get("stale"):
                abort = "Not done: the screen changed since you planned this. Plan again from the new screenshot and parts."
            elif r.get("no"):
                abort = "Not done: the person said no to an earlier step."
            elif r.get("error") and act.get("kind") == "computer":
                abort = "Not executed: an earlier computer action in this turn failed."
        if taught and not self.stopping:
            said, advance = self.wait_for_press()
            taught["text"] = ("The person said something instead of pressing; read it." if said else
                              "The person asked for the next step. Check the new screen before continuing." if advance else
                              "The person pressed something; the new screenshot shows what it did. Show the next step, or say it is done.")
        return results, said, asked

    def conf_speed_changed(self) -> bool:
        s = conf_get("speed", "normal")
        if s != self.speed:
            self.speed = s
            if hasattr(self.hands, "speed"):
                try:
                    self.hands.speed = s
                except Exception:
                    pass
            return True
        return False

    def pause(self) -> list:
        """The person has the computer until they say go on (or say anything else)."""
        self.set_state("paused", self.say("paused, you have it"))
        lines: list = []
        quiet = time.time()
        while not self.stopping:
            if self.locked():
                self.stop("locked")
                break
            got = self.read_inbox()
            if got:
                lines = self.heard(got)
                break
            if time.time() - quiet > self.idle:
                self.stop("idle")
                break
            time.sleep(0.1)
        self.pending_touch = []
        self.since_ms = now_ms()
        if not self.stopping:
            self.set_state("working", self.say("Going on"))
        return lines

    def wait_for_person(self) -> list:
        self.set_state("listening")
        while not self.stopping:
            if self.locked():
                self.stop("locked")
                break
            got = self.heard(self.read_inbox())
            if got:
                self.set_state("working", self.say("Looking…"))
                return got
            if time.time() - self.last_heard > self.idle:
                self.stop("idle")
                break
            time.sleep(0.1)
        return []

    def work(self, text: str) -> None:
        self.since_ms = now_ms()
        self.pending_touch = []
        self.set_state("working", self.say("Looking…"))
        self.adapter.begin(text, self.look_now())
        for _ in range(MAX_ROUNDS):
            turn = self.model_turn()
            if turn is None or self.stopping:
                return
            if turn.notes:
                self.set_state("working", turn.notes[-1].split("\n")[0][:120])
            if turn.text:
                self.show_words(turn.text)
            if not turn.acts:
                return
            results, said, asked = self.do_acts(turn)
            if self.stopping:
                return
            if asked and not said:
                said = self.wait_for_person()
                if self.stopping:
                    return
            self.adapter.reply(results, self.look_now(), said)
        self.show_words(self.say("I stopped to check with you. Say go on and I carry on."))

    def run(self) -> None:
        write_atomic(self.path("pid"), "%d\n" % os.getpid())
        with self.lock:
            self.items.clear()
            self.write_draw()
        self.set_state("listening", self.say("listening"))
        self.rec.write(start=self.engine_name, model=self.model)
        try:
            self.load_manifest()
            while not self.stopping:
                if self.locked():
                    self.stop("locked")
                    break
                lines = self.heard(self.read_inbox())
                if not lines:
                    if time.time() - self.last_heard > self.idle:
                        self.stop("idle")
                        break
                    time.sleep(0.1)
                    continue
                self.work("\n".join(lines))
                self.last_heard = time.time()
                if not self.stopping:
                    self.set_state("listening", self.step if self.mode == "working" and self.step else self.say("listening"))
        finally:
            # Wayland proxies must be destroyed before their display. Python
            # can collect them in the opposite order at interpreter shutdown.
            try:
                self.hands.close()
            finally:
                self.finish()


def adapter_for(info: dict, run: str):
    """Only API engines read an API key. Signed-in harnesses return plans for the same checked loop."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_MODEL")
    if fake:
        return models.Scripted(fake, run)
    engine = info.get("engine", "")
    if engine in ("claude", "codex"):
        from harness import Harness
        return Harness(engine, info.get("binary") or engine, info.get("model") or "", info.get("effort") or "medium", run)
    rc, key = bridge("key", engine, timeout=20)
    key = key.strip()
    if rc != 0 or not key:
        return None
    rc, mpath = 0, os.path.join(run, "manifest.json")
    rc, out = bridge("manifest", timeout=60)
    write_atomic(mpath, out if rc == 0 and out.strip() else "[]")
    rc, out = bridge("tools", engine, mpath, timeout=60)
    try:
        tools = json.loads(out) if rc == 0 else []
    except ValueError:
        tools = []
    if engine == "openai":
        return models.OpenAI(key, info.get("model", ""), tools, endpoint=info.get("endpoint", ""), effort=info.get("effort") or "medium")
    return models.Anthropic(key, info.get("model", ""), tools, effort=info.get("effort") or "medium")


def main() -> int:
    run = run_dir()
    os.makedirs(run, mode=0o700, exist_ok=True)
    rc, out = bridge("engine", timeout=30)
    try:
        info = json.loads(out)
    except ValueError:
        info = {}
    if not os.environ.get("TAKUMI_HANDS_FAKE_MODEL") and (not info.get("engine") or info.get("why")):
        print(info.get("why") or "Hands has no engine.", file=sys.stderr)
        return 3
    try:
        import act  # noqa: E402  lib/hands/act.py
        import see  # noqa: E402  lib/hands/see.py
    except ImportError as e:
        print("Hands' eyes and hands are missing: %s" % e, file=sys.stderr)
        return 1
    adapter = adapter_for(info, run)
    if adapter is None:
        print("Hands could not read its key.", file=sys.stderr)
        return 3
    engine = Engine(adapter, see, act, info.get("engine", "") or "fake", info.get("model", ""))

    def on_signal(signum, frame):
        engine.stop("asked")

    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, on_signal)
    engine.run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
