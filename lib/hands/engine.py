#!/usr/bin/env python3
"""Hands' engine (docs/hands.md, "How it works"), run in the background by `takumi hands start`.

It reads what the person says from the inbox, sends the engine (models.py, harness.py) what was said and what it now sees
(see.py), and does the acts that come back, each one shown before it happens (show.py): a Takumi command (through
lib/hands.sh, the assistant's own checks and risk), a named part, the pointer and keys (act.py), a drawing, a question,
or a step taught (the place marked and why, then it waits until the person has done it).
It talks to the shell through $XDG_RUNTIME_DIR/takumi/hands/:

  pid          this process, in a file it keeps locked for as long as it lives: whoever waits for the lock (the shell)
               knows the moment Hands is gone, however it went
  state.json   {rev, on, mode, phase, step, task, parts, at, asked, how, words, app, app_id, engine, model, since, session,
               teaching, looks, coming, sees, seen, tally, did}
                 mode   listening, working, waiting (on the person), paused (the person has the computer), stopping
                 phase  while working: look, think or act
                 step   what it is doing now; task: the whole of it in two to four words
                 asked  the person's own words, and how they came (typed, voice-held, voice-free)
                 parts  what they asked for in their own words, a part for each thing of it; at: the one Hands is on, from
                        0, and their number once all of it is done
                 words  what Hands said last; app, app_id: the program in front when it last looked
                 sees   how much of the screen its engine is shown: screen, window or names
                 looks  who is shown the screen now, where the screen itself had no room to say so
                 coming the act that is shown, or was when the person took the computer, in words
                 seen   the pictures that left the computer: {n, at, of, to}
                 tally  what this task did: {n: acts, back: of those, with an Undo, final: done after a yes}
                 did    its last acts: [{t, words, undo: whether `takumi hands undo <t>` puts it back, final}]
  draw.json    what the overlay draws (show.py)
  inbox        a line each, "<typed|voice-held|voice-free>\t<words>" (takumi hands tell, the Core), or "control\t<go|wait|
               clear>" from a button; what said.py understands is acted on here, the rest is the engine's to read
  ask.json     a question that waits on the person: {id, kind, question, detail, yes, no, countdown, facts, options, …}
  answer       "<id> yes", "<id> no", or "<id> 2" for the second of its options
  touched      the shell: a line "<epoch ms> 1" when the seat came to life (the pointer, a key, a finger), "<epoch ms> 0"
               when it came to rest, "<epoch ms> -" when it starts to look and cannot know yet. Which of it was the person
               and which Hands is told here, as only the engine knows its own acts to the millisecond. "<epoch ms> core"
               when the Core takes the keys (the Palette, a panel, talking): that is no touch, but nothing is pressed or
               typed until one of the others says it let go, or it would go to the Core
  own          act.py: a line "<epoch ms> <kind>" for each act Hands injected (lib/hands-own.sh)

What it will not do without the person is enforced here, not only asked of the engine (guard.py holds the words): an act
whose target reads as sending, posting, paying, deleting or submitting waits on ask.json for a yes, however long (only
where hands.toml says confirm = "countdown" does it go on after three seconds), and runs only if what is about to run is
still what the person said yes to (a yes covers that one act); risk 1 and 2 commands ask; it never types into a
password or secret field; it never logs out, powers off, restarts, sleeps or locks, and says so; it stops when the screen
locks; it lets go the moment the person touches the computer or says something. Each act is checked twice: before it is
shown, and again when its time has come (see.recheck(), see.glance()), and keys go only to the window that was in front
when they were planned (see.focus_now(), before every batch). When something changed, nothing is done and the engine is
told to look again. Every act is a line in the session's record (record.py), which Earlier reads. Pictures stay in memory.
"""
from __future__ import annotations

import collections
import contextlib
import fcntl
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

import guard  # noqa: E402
import models  # noqa: E402
import record  # noqa: E402
import said  # noqa: E402
import show  # noqa: E402
from desk import Words, always, app_name, bridge, conf_get, now_ms, run_dir, write_atomic  # noqa: E402
from ground import Ground  # noqa: E402

IDLE = float(os.environ.get("TAKUMI_HANDS_IDLE", "600"))   # ten minutes with nothing said and nothing to do
COUNTDOWN = 3                # seconds before a held act goes on by itself, where the person chose the countdown
OWN_WINDOW = 400             # ms: a touch this close to one of Hands' own acts is Hands'
SEAT_REST = 900              # ms: the seat comes to rest this soon after Hands' own act at the latest; if not, someone is at it
ANSWERED = 1000              # ms: after an answer, the hand that gave it is still on its way back
FOR_CORE = 600               # ms: a touch this soon before the Core opened was the key or the press that opened it
MAX_ROUNDS = 60              # rounds for one instruction before Hands checks with the person
ASKS = 3                     # times a held act is put to the person again when the screen changed it after a yes
# Seconds an act is shown before it happens once the line is at it, by hands.toml's speed: the first of a task, or in a
# window that was not in front before, and one that follows on it. An act that cannot be taken back never runs on time.
SHOWN = {"slow": (1.6, 0.6), "normal": (1.0, 0.3), "fast": (0.5, 0.15)}
WAY = (0.33, 0.17)           # and the time the line takes to get there (shell/Hands/Line.js, travel())
LIGHT = {"scroll": 0.35, "move": 0.3}      # what changes nothing needs less
FOLLOWS = 3                  # times the line comes in again at a part that moved while it was shown
SHOW_AGAIN = 8.0             # seconds after which a step nobody has done is pointed out once more
LETS_GO = 15.0               # seconds a dropped answer may take to end before another way of asking is made
LEFT = 2.0                   # seconds the line stays, still and grey, when the person takes the computer
if os.environ.get("TAKUMI_HANDS_SHOWN"):                   # for tests
    SHOWN, WAY = dict.fromkeys(SHOWN, (float(os.environ["TAKUMI_HANDS_SHOWN"]), float(os.environ["TAKUMI_HANDS_SHOWN"]) / 2)), (0, 0)
AHEAD = 5                    # acts of the same answer marked as coming
LOG = 6                      # acts of the task the shell is told
REST = (0.12, 1.0)           # seconds the screen is given to come to rest before it is looked at again: at least, at most
LOCK_OFTEN, LOCK_ALSO = 0.25, 3.0      # seconds between looks at Takumi's own Lock, and at any other
LOOKS_AT = ("screen", "window", "names")

# How a line of the inbox came, as the engine is told it.
HOW = {"typed": "typed", "voice-held": "said, holding the talk key", "voice-free": "heard while listening freely"}
GIVEN_BACK = "(Takumi) The person had the computer for a moment and has given it back. Look at the screen as it is now and go on."
FIELDS = {"entry", "text", "combo box", "spin button", "search box", "editbar", "date editor"}
CHOSEN = {"list item", "table cell", "table row", "tree item", "page tab", "radio button", "radio menu item", "icon", "option"}
FILE = re.compile(r"[^\s/\\][^/\\]*\.(?:pdf|docx?|xlsx?|pptx?|odt|ods|odp|txt|csv|zip|gz|7z|png|jpe?g|webp|gif|heic|mp3|mp4|mov|mkv|ics|key|pages|numbers)\b", re.I)
MONEY = re.compile(r"(?:[$€£¥₹₩₺₽₦₱฿₫]|\b(?:usd|eur|gbp|chf|jpy|cny|kes|tzs|ugx|brl|mxn|inr|cad|aud|sek|nok|dkk|pln|kr|rs|ksh|tsh)\b)\s*\d(?:[\d.,\s]*\d)?|"
                   r"\d[\d.,\s]*\s*(?:[$€£¥₹₩₺₽₦₱฿₫]|\b(?:usd|eur|gbp|chf|jpy|cny|kes|tzs|ugx|brl|mxn|inr|cad|aud|sek|nok|dkk|pln|kr|rs|ksh|tsh)\b|元|円)", re.I)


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


def short(text, most: int = 60) -> str:
    text = " ".join(str(text or "").split())
    return text if len(text) <= most else text[:most - 1].rstrip() + "…"


class TookOver(Exception):
    """The person touched the computer: raised before anything more is sent, and while Hands waits or thinks."""


class Spoke(Exception):
    """The person said something new while an act was coming or the engine was thinking."""


class Stopped(Exception):
    """Hands is to stop: asked, locked, idle."""


class FocusMoved(Exception):
    """Raised from act.py's on_act, before a batch of keys or text is sent, when the window in front is no longer
    the one that was in front when the act was planned (or niri could not say)."""


class Coming:
    """What comes while the engine's answer is still being written (models.py, `on`), kept for the loop to show: it is
    called from the thread that reads the answer."""

    def __init__(self):
        self.doing, self.said, self.task, self.first = "", "", {}, None

    def note(self, text):
        self.doing = text

    def words(self, text):
        self.said = text

    def act(self, act):
        if act.get("kind") == "task":
            self.task = act.get("input") or {}
        elif self.first is None:
            self.first = act


class Engine:
    def __init__(self, adapter, see, act, engine_name: str = "", model: str = "", idle: float = IDLE, make=None):
        """adapter: the engine's own way of being asked (models.py, harness.py), or make(), which makes it while the person
        already speaks: Hands is on at once, and only the first answer waits for it."""
        self.dir = run_dir()
        os.makedirs(self.dir, mode=0o700, exist_ok=True)
        self.adapter = adapter
        self.make = make
        self.ready = threading.Event()
        self.unready = ""           # why nothing can be asked yet, in words: tried again with the next instruction
        self.dropped = None         # the thread of an answer that is not wanted any more, while it still ends
        self.see = see
        self.say = Words()
        self.engine_name = engine_name
        self.model = model
        self.idle = idle
        self.hands = act.Hands(on_act=self._on_act)
        self.rec = record.Record()
        self.lock = threading.RLock()
        self.show = show.Show(self.path("draw.json"), see)
        self.pos = {"inbox": 0, "touched": 0, "own": 0}
        self.queued: list = []
        self.own_times: collections.deque = collections.deque(maxlen=400)
        self.pending_touch: list = []
        self.seat = 0               # since when the seat has been alive (epoch ms), 0 at rest
        self.since_ms = now_ms()
        self.stopping = False
        self.stop_why = ""
        # What the shell is told.
        self.rev_state = 0
        self.mode, self.step, self.task, self.asked, self.words, self.phase = "listening", "", "", "", "", ""
        self.how = "typed"
        self.parts_asked: list = []
        self.at = 0
        self.wrong = False          # what it said last is something you have to know: it stays on show
        self.log: list = []
        self.seen = {"n": 0, "at": 0, "of": "", "to": ""}
        self.tally = {"n": 0, "back": 0, "final": 0}
        self.started = int(time.time())
        # What Hands saw last, and how places in it are places on the screen.
        self.look: dict = {}
        self.origin = (0, 0)
        self.view = (0, 0)
        self.scale = 1.0
        self.output = ""
        self.sees = "screen"
        self.blind = False          # True while a secret question is open: no screenshot, no parts read
        self.last_round = None
        self.done_since_look = False
        # Hearing, and what it understands by itself.
        self.last_heard = time.time()
        self.goes = self.waits = False
        self.lock_seen = self.lock_seen_other = 0.0
        self.locked_now = False
        self.touch_seen = 0.0
        self.core = False           # the Core has the keys: nothing is pressed or typed until it lets go
        self.touch_at = 0           # when the person last touched the computer (ms)
        self.unavailable_said = False
        self.manifest_path = os.path.join(self.dir, "manifest.json")
        self.manifest: dict = {}
        # The act under way.
        self.question_prefix = "q%d-" % time.time_ns()
        self.qn = 0
        self.chosen = ""
        self.pinned = None          # (window id,) the keys of the act under way may go to; None outside an act
        self.batches = 0            # batches of keys or text the act under way has sent
        self.approval = None        # {"q", "what"}: the one act the person just said yes to, until it runs
        self.checked: dict = {}     # what go_ahead() last found the act to be, just before it ran
        self.place_in = (1, 1, [])  # which act of the answer this is, of how many, and the ones after it
        self.shown_early = None     # the first act of an answer still being written, and since when it is shown
        self.worked_in = None       # the window the last act was in, None before the first of a task
        self.looks = ""             # who is shown the screen now, where the screen itself has no room to say so
        self.looked: set = set()    # the windows that was said of in this task
        self.coming = ""            # the act that is shown or was broken off, in words
        self.lesson: dict = {}      # the step being taught
        self.session_keys = guard.SESSION_CHORDS | guard.niri_session_binds(os.path.expanduser("~"))

    @property
    def items(self):
        return self.show.items

    # --- Files the shell reads ---

    def path(self, name: str) -> str:
        return os.path.join(self.dir, name)

    def set_state(self, mode: str | None = None, step: str | None = None, on: bool = True, *, phase: str = "", teaching=False) -> None:
        with self.lock:
            if mode is not None:
                self.mode = mode
            if step is not None:
                self.step = step[:200]
            self.phase = phase
            self.rev_state += 1
            write_atomic(self.path("state.json"), json.dumps(
                {"rev": self.rev_state, "on": on, "mode": self.mode, "phase": phase, "step": self.step, "task": self.task,
                 "parts": self.parts_asked, "at": self.at, "asked": self.asked, "how": self.how, "words": self.words,
                 "app": self.app(), "app_id": (self.look.get("focused") or {}).get("app_id", ""), "output": self.output,
                 "engine": self.engine_name, "model": self.model, "since": self.started, "session": str(os.getpid()),
                 "teaching": teaching, "wrong": self.wrong, "looks": self.looks, "coming": self.coming, "sees": self.sees, "seen": self.seen, "tally": self.tally, "did": self.log[-LOG:]},
                ensure_ascii=False))

    def speak(self, text: str) -> None:
        """What Hands says, in the Core."""
        text = text.strip()
        if not text:
            return
        self.words = text[:1200]
        self.rec.write(words=text)
        self.set_state(step=text.split("\n")[0][:120], phase=self.phase)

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

    # --- Hearing ---

    def read_inbox(self) -> list:
        """New inbox lines as (how it came, words): "<typed|voice-held|voice-free>\t<words>", or words alone (typed)."""
        out, self.queued = self.queued, []
        for line in self.read_lines("inbox"):
            how, sep, words = line.partition("\t")
            if not sep or how not in HOW and how != "control":
                how, words = "typed", line
            if words.strip():
                out.append((how, words.strip()))
        if out:
            self.last_heard = time.time()
        return out

    def hear(self, go_on: bool = False) -> list:
        """What the person said, kept in the record and marked for the engine with how it came. What Hands understands by
        itself is not for the engine: stop ends it at once, wait and go on are noted for whoever waits on them (self.waits,
        self.goes). With go_on, nothing waits on a "go on", so it is an instruction like any other."""
        out = []
        for how, words in self.read_inbox():
            kind = words if how == "control" else said.kind(words)
            if how == "control" and kind == "clear":
                self.show.clear()
            elif kind == "stop":
                if how != "control":
                    self.rec.write(said=words, came=how)
                self.stop("asked")
                return []
            elif kind == "wait":
                self.waits = True
            elif kind == "go" and not go_on:
                self.goes = True
            elif how == "control":
                out.append("(typed) Go on.")
            else:
                self.rec.write(said=words, came=how)
                self.how = how
                out.append("(%s) %s" % (HOW[how], words))
        return out

    def news(self) -> bool:
        """Whether the person said something that ends what is going on, kept for hear(). "Go on" ends nothing."""
        self.queued = [(how, words) for how, words in self.read_inbox()
                       if (words if how == "control" else said.kind(words)) != "go"]
        return bool(self.queued)

    @staticmethod
    def _ms(line: str):
        try:
            v = float(line.split()[0])
        except (ValueError, IndexError):
            return None
        return int(v if v > 1e11 else v * 1000)

    def read_touched(self) -> list:
        """New lines of `touched`: [(when, what)], what one of "1", "0", "-", "core" or the name of a source that saw more
        ("press"). Keeps since when the seat has been alive, and whether the Core has the keys."""
        out = []
        for line in self.read_lines("touched"):
            t = self._ms(line)
            if t is None:
                continue
            what = (line.split() + ["1"])[1]
            if what in ("0", "core"):
                self.seat = 0
            elif what in ("1", "-"):
                self.seat = t
            if what in ("0", "1", "-", "core"):
                self.core = what == "core"
            out.append((t, what))
        return out

    def touched(self) -> bool:
        """The person moved the pointer or pressed a key since the last act, and it was not one of Hands' own; or they are
        at it now, which is told by the seat not coming to rest after Hands' last act."""
        for l in self.read_lines("own"):        # a part pressed by name sends no input, so it explains none
            t = self._ms(l)
            if t is not None and l.split()[1:2] != ["part"]:
                self.own_times.append(t)
        for t, what in self.read_touched():
            if what == "core":                  # what opened the Core was meant for it
                self.pending_touch = [p for p in self.pending_touch if t - p > FOR_CORE]
            elif what not in ("0", "-") and t > self.since_ms:
                self.pending_touch.append(t)
        while self.pending_touch:
            t = self.pending_touch.pop(0)
            if not any(-50 <= t - o <= OWN_WINDOW for o in self.own_times):
                self.pending_touch = []
                self.touch_at = t
                return True
        last = max([self.seat, self.since_ms] + ([self.own_times[-1]] if self.own_times else []))
        if self.seat and now_ms() - last > SEAT_REST:
            self.touch_at = now_ms()
            return True
        return False

    def fresh_start(self, also: int = 0) -> None:
        """What the person did until now (and for `also` ms more) is no touch that hands the computer over."""
        self.since_ms = now_ms() + also
        self.pending_touch = []

    def watch(self, seconds: float) -> None:
        """Waits, and stops waiting the moment the person touches the computer or says something, or Hands is to stop. While
        the Core has the keys the wait goes on: they are talking to Takumi, and what Hands typed would land there."""
        end = time.monotonic() + seconds
        while True:
            if not self.stopping and self.locked():
                self.stop("locked")
            if self.stopping:
                raise Stopped
            if self.touched():
                raise TookOver
            if self.news():
                raise Spoke
            left = end - time.monotonic()
            if left <= 0 and not self.core:
                return
            time.sleep(min(max(left, 0.01), 0.03))

    # --- Locked, stopped ---

    def locked(self) -> bool:
        """Takumi's own Lock is told by its files (commands/lock/main), cheaply enough to ask while an act is coming; any
        other lock by the programs that know, less often."""
        now = time.monotonic()
        if now - self.lock_seen < LOCK_OFTEN:
            return self.locked_now
        self.lock_seen = now
        try:
            with open(os.path.join(os.path.dirname(self.dir), "lock.pid"), encoding="ascii") as f:
                pid = int(f.read().strip())
            with open("/proc/%d/cmdline" % pid, "rb") as f:
                if b"takumi-lock" in f.read():
                    self.locked_now = True
                    return True
        except (OSError, ValueError):
            pass
        if self.lock_seen_other and now - self.lock_seen_other < LOCK_ALSO:
            return self.locked_now
        self.lock_seen_other = now
        locked = False
        try:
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
        self.show.end()
        for f in ("ask.json", "manifest.json"):
            try:
                os.remove(self.path(f))
            except OSError:
                pass
        self.set_state("stopping", "", on=False)
        self.rec.write(end=self.stop_why or "stopped")
        write_atomic(self.path("ended"), (self.stop_why or "stopped") + "\n")      # for hands_engine_run, which says it
        try:
            with open(self.path("pid"), encoding="ascii") as f:
                mine = f.read().strip() == str(os.getpid())
            if mine:
                os.remove(self.path("pid"))
        except OSError:
            pass

    # --- Seeing ---

    def look_now(self) -> dict:
        # While the person types a secret (a "secret" question open), Hands does not look: no screenshot, no parts.
        if self.blind:
            return {"text": "The screen is not looked at while the person types a password or code.", "picture": None}
        self.sees = conf_get("sees", "screen")
        if self.sees not in LOOKS_AT:
            self.sees = "screen"
        self.settle()
        try:
            look = self.see.look(None, limits=getattr(self.adapter, "limits", None) or models.LIMITS)
        except Exception as e:
            return {"text": "The screen could not be read (%s)." % e, "picture": None}
        self.look = look or {}
        self.done_since_look = False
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
        self.origin, self.view = (ox, oy), (0, 0)
        self.show.look(self.look, self.origin)
        self.show.aside()
        picture = self.look.get("picture") or None
        if self.sees == "names":
            picture = None
        elif self.sees == "window":
            picture = self.window_only()
        if picture:
            self.seen = {"n": self.seen["n"] + 1, "at": now_ms(), "of": self.app() if self.sees == "window" else "screen", "to": self.who()}
        text = self.describe(bool(picture))
        self.tell_looking(bool(picture))
        return {"text": text, "picture": picture}

    def tell_looking(self, picture: bool) -> None:
        """Who gets the picture, said once for each window of a task while the engine reads it: at the window itself, else in
        the Core."""
        w = self.planned_focus()
        if not picture or w in self.looked:
            return
        self.looked.add(w)
        says = self.say("{who} is looking at this window", who=self.who()) if self.sees == "window" else self.say("{who} is looking at your screen", who=self.who())
        self.looks = "" if self.show.looking(says) else says

    def looked_enough(self) -> None:
        self.show.drop("look")
        self.looks = ""

    def window_only(self):
        """The picture of the window in front and nothing round it; places in it are counted from its corner."""
        w = self.show.window
        if not w:
            return None
        x, y = max(0, w["x"]), max(0, w["y"])
        box = (x, y, min(w["x"] + w["w"], self.show.size[0]) - x, min(w["y"] + w["h"], self.show.size[1]) - y)
        try:
            picture = self.see.closer(box, getattr(self.adapter, "limits", None) or models.LIMITS)
            wide, _ = self.see.picture_size(picture)
        except Exception:
            return None
        if not wide or box[2] <= 0:
            return None
        self.view, self.scale = (x, y), wide / box[2]
        return picture

    def settle(self) -> None:
        """After acts, the screen is looked at once it has come to rest: a page that is still arriving would be planned on
        as it was."""
        if not self.done_since_look or not hasattr(self.see, "picture_now"):
            return
        w, start, last = self.show.window, time.monotonic(), None
        box = tuple(w[k] for k in ("x", "y", "w", "h")) if w else None
        time.sleep(REST[0])
        while time.monotonic() - start < REST[1] and not self.stopping:
            try:
                now = Ground.read(self.see.picture_now(), *self.show.size)
            except Exception:
                now = None
            if now is None:             # nothing here reads pictures: a fair guess instead
                time.sleep(0.15)
                return
            if last is not None and now.changed(last, box) < 0.004:
                return
            last = now
            time.sleep(0.06)

    def to_global(self, x, y):
        return (int(round(self.origin[0] + self.view[0] + float(x) / self.scale)),
                int(round(self.origin[1] + self.view[1] + float(y) / self.scale)))

    def to_shot(self, gx, gy):
        return (int(round((gx - self.origin[0] - self.view[0]) * self.scale)),
                int(round((gy - self.origin[1] - self.view[1]) * self.scale)))

    def to_local(self, x, y):
        """A place of the picture in the output's own logical pixels, as the overlay draws."""
        return int(round(self.view[0] + float(x) / self.scale)), int(round(self.view[1] + float(y) / self.scale))

    def parts(self) -> list:
        return [p for p in (self.look.get("parts") or []) if isinstance(p, dict)]

    def part(self, pid):
        return next((p for p in self.parts() if str(p.get("id")) == str(pid)), None)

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

    def window_words(self) -> str:
        f = self.look.get("focused") or {}
        return "%s %s" % (f.get("app_id", ""), f.get("title", ""))

    def describe(self, picture: bool = True) -> str:
        look = self.look
        w, h = look.get("width", 0), look.get("height", 0)
        now = time.time()
        since = "" if self.last_round is None else "; %.1f s since the last round" % (now - self.last_round)
        self.last_round = now
        lines = ["Time: %s%s." % (time.strftime("%H:%M:%S, %A %d %B %Y", time.localtime(now)), since)]
        if not picture:
            lines.append("There is no screenshot: work by the named parts, the keys and Takumi's commands."
                         + ("" if self.sees == "screen" else " The person chose that you are shown names only."
                            if self.sees == "names" else ""))
        elif self.sees == "window":
            lines.append("The screenshot shows only the window in front, as the person chose; every x and y you give is in its pixels.")
        else:
            lines.append("Screen %s: the screenshot is %d×%d pixels; every x and y you give is in its pixels."
                         % (self.output or "?", round(w * self.scale), round(h * self.scale)))
        f = look.get("focused")
        if f:
            lines.append("In front: %s, “%s”." % (f.get("app_id", ""), f.get("title", "")))
        wins = [x for x in (look.get("windows") or []) if isinstance(x, dict)][:20]
        if wins and self.sees != "window":
            lines.append("Windows:")
            lines += ["- %s “%s”%s" % (x.get("app_id", ""), x.get("title", ""), " (in front)" if x.get("focused") else "") for x in wins]
        mine = ["%s %s%s" % (k, i["kind"], " “%s”" % short(i["text"], 40) if i.get("text") else "")
                for k, i in self.items.items() if k not in ("next", "look")]
        if mine:
            lines.append("Drawn by you and still there: %s." % ", ".join(mine))
        parts = self.parts()
        if parts:
            lines.append("Named parts of the window in front (press, fill or choose them by id):")
            for p in parts:
                cx, cy = self.to_shot((p.get("x", 0) or 0) + (p.get("w", 0) or 0) / 2.0, (p.get("y", 0) or 0) + (p.get("h", 0) or 0) / 2.0)
                bits = "%s %s “%s”" % (p.get("id"), p.get("role", ""), p.get("name", ""))
                bits += " (use id, screen position unknown)" if p.get("local_only") else " at %d,%d" % (cx, cy) if picture else ""
                if p.get("states"):
                    bits += " [%s]" % ", ".join(p["states"])
                if p.get("text") and not guard.secret_part(p):
                    bits += " holds “%s”" % str(p["text"])[:80]
                if guard.secret_part(p):
                    bits += " (secret: never type into it)"
                lines.append(bits)
        else:
            lines.append("The window in front names none of its parts: use %s." % ("the pointer and keys" if picture else "the keys"))
        return "\n".join(lines)

    # --- Asking the person ---

    def ask(self, kind: str, question: str, detail: str = "", yes: str = "", no: str = "", countdown: int = 0, **more) -> str:
        """ask.json, then the answer: yes, no, timeout (the countdown ran out), stopped, said (something else, left for
        hear()), acted (what is asked about went from the screen: the person pressed it themselves), changed (what the yes
        would cover is no longer what is shown), or for a question with
        options chosen (self.chosen, in their words). It is given in the Core, or said or typed to Hands; a yes only typed
        or said holding the talk key, never overheard."""
        while self.core and not self.stopping and not self.locked():     # they are writing in the Core: a question would take its place
            self.touched()
            time.sleep(0.05)
        self.qn += 1
        qid = self.question_prefix + str(self.qn)
        options = [str(o) for o in more.get("options") or []]
        still = more.pop("still", None)         # how what is asked about stands, for a held act: "", "gone" or "changed"
        # The Core shows these as written, so each is in the person's language here: a sentence of Takumi's own
        # through Words (already filled ones come back as they are), the engine's own question as it asked it.
        q = {"id": qid, "kind": kind, "question": question if kind == "choice" else self.say(question),
             "detail": self.say(detail) if detail else "", "countdown": countdown, "yes": self.say(yes or "Yes"),
             "no": self.say(no or "Stop"), **more}
        question = q["question"]
        if kind == "secret":
            self.blind = True
        write_atomic(self.path("ask.json"), json.dumps(q, ensure_ascii=False))
        before = self.mode
        self.set_state("waiting", question)
        deadline = time.time() + countdown + 0.4 if countdown else None
        answer = "stopped"
        self.chosen = ""
        asked_at = self.last_heard = time.time()
        looked, gone = asked_at, 0
        while not self.stopping:
            if self.locked():
                self.stop("locked")
                break
            try:
                with open(self.path("answer"), encoding="utf-8") as f:
                    line = f.readline().split()
            except OSError:
                line = []
            if len(line) >= 2 and line[0] == qid:
                if line[1] in ("yes", "no"):
                    answer = line[1]
                    break
                if line[1].isdigit() and 1 <= int(line[1]) <= len(options):
                    answer, self.chosen = "chosen", options[int(line[1]) - 1]
                    break
            spoken = self.answered(kind, options)
            if spoken == "unsure":              # a yes overheard, or half a yes: the Core says how one is given
                if not q.get("say"):
                    q["say"] = True
                    write_atomic(self.path("ask.json"), json.dumps(q, ensure_ascii=False))
            elif spoken:
                answer = spoken
                break
            if deadline and time.time() >= deadline:
                answer = "timeout"
                break
            if still and time.time() - looked >= 0.3:
                looked = time.time()
                how = still()
                if how == "changed":
                    answer = "changed"
                    break
                gone = gone + 1 if how == "gone" else 0
                if gone > 1:                    # the person pressed it themselves, or closed it: nothing is left to ask
                    answer = "acted"
                    break
            if kind == "choice" and time.time() - max(asked_at, self.last_heard) > self.idle:
                self.stop("idle")
                break
            time.sleep(0.05)
        try:
            os.remove(self.path("ask.json"))
        except OSError:
            pass
        self.blind = False
        self.rec.write(asked=question, why=kind, answer=self.chosen or answer)
        self.set_state(before if before != "waiting" else "working")
        # What the person did while answering (a key or a press in the Core) is not a touch that pauses Hands.
        self.fresh_start(ANSWERED if answer in ("yes", "no", "chosen", "acted", "changed") else 0)
        return answer

    def answered(self, kind: str, options: list) -> str:
        """What was said to Hands while a question is open: yes, no, chosen, stopped or said; "unsure" for a yes that does
        not count; "" for nothing."""
        lines = self.read_inbox()
        for i, (how, words) in enumerate(lines):
            meant = words if how == "control" else said.kind(words, asked=kind != "choice")
            if meant == "stop":
                self.stop("asked")
                return "stopped"
            if how == "control" or meant == "wait":
                continue                        # it waits already
            if kind == "choice":
                plain = said.plain(words)
                at = next((n for n, o in enumerate(options, 1) if plain in (str(n), said.plain(o))), 0)
                if at:
                    self.chosen = options[at - 1]
                    return "chosen"
            elif meant == "no":
                self.rec.write(said=words, came=how)
                return "no"
            elif meant in ("yes", "go"):
                if kind == "secret" or meant == "yes" and how != "voice-free":
                    self.rec.write(said=words, came=how)
                    return "yes"
                return "unsure"
            self.queued = lines[i:]             # something else: for the engine to read
            return "said"
        return ""

    def facts(self, box, pays: bool = False) -> list:
        """What the window itself says will go, to whom or for how much, beside the question: [(name, value, part), …],
        four at most. Never the engine's own words for it."""
        out: list = []
        parts = [p for p in self.parts() if not guard.secret_part(p) and not p.get("went")]
        parts.sort(key=lambda p: (round((p.get("y") or 0) / 12), p.get("x") or 0))
        near = lambda p: abs((p.get("x") or 0) - box[0]) + abs((p.get("y") or 0) - box[1]) if box else 0  # noqa: E731
        if pays:
            sums = [p for p in parts if MONEY.search("%s %s" % (p.get("name", ""), p.get("text", "")))]
            out += [("", short(p.get("text") if MONEY.search(str(p.get("text", ""))) else p.get("name"), 80), p) for p in sorted(sums, key=near)[:2]]
        fields = [p for p in parts if (p.get("role") in FIELDS or "editable" in (p.get("states") or [])) and str(p.get("text") or "").strip()]
        fields.sort(key=lambda p: "multi-line" in (p.get("states") or []) or len(str(p["text"])) > 90)
        out += [(short(p.get("name"), 24).rstrip(":"), short(p["text"], 80), p) for p in fields]
        chosen = [p for p in parts if "selected" in (p.get("states") or []) and p.get("name")]
        if chosen and not fields:
            names = [short(p["name"], 48) for p in chosen[:2]]
            more = len(chosen) - len(names)
            out.append(("", ", ".join(names) + (" + %d" % more if more else ""), chosen[0]))
        files = [p for p in parts if p not in chosen and p not in fields and FILE.search(str(p.get("name", "")))]
        if fields and files and len(files) <= 3:
            out.insert(min(len(out), 3), ("", short(", ".join(str(p["name"]) for p in files), 80), files[0]))
        if not out:                             # a dialog's own sentence
            says = [p for p in parts if p.get("role") in ("label", "static", "heading", "alert", "paragraph") and len(str(p.get("name", ""))) > 12]
            out += [("", short(p["name"], 120), p) for p in sorted(says, key=near)[:1]]
        seen: set = set()
        return [f for f in out if not (f[1] in seen or seen.add(f[1]))][:4]

    def finishes(self, name: str, facts: list) -> dict:
        """The words beside a button that waits for a yes, so that they and its own name read as one: {"before", "after"},
        one for each side they may stand on. Made of what the window says, never of what the engine does."""
        if guard.PAYS.search(name):
            sums = [m.group(0) for m in (MONEY.search(f[1]) for f in facts) if m]
            if sums:
                return {"before": self.say("{sum} is paid when you press", sum=sums[0]), "after": self.say("pays {sum}", sum=sums[0])}
        elif guard.DELETES.search(name):
            return {"before": self.say("Gone for good when you press"), "after": self.say("cannot be undone")}
        else:
            who = next((f[1] for f in facts if guard.WHO.match(f[0])), "")
            if who:
                people = [re.sub(r"\s*<[^>]*>?", "", w).strip(' "') or w.strip(" <>") for w in re.split(r"[,;]\s*(?![^<]*>)", who) if w.strip()]
                who = short(people[0], 32) + (" + %d" % (len(people) - 1) if len(people) > 1 else "")
                return {"before": self.say("{who} gets it when you press", who=who), "after": self.say("goes to {who}", who=who)}
        return {"before": self.say("When you are ready, press"), "after": self.say("waits for you")}

    def there(self, act) -> bool:
        """Whether what a held act is about is still on the screen: its window, and the part itself where it has a name.
        Unsure is yes."""
        g = self.glance()
        if g is None:
            return True
        i = act.get("input") or {}
        w, p = focused_of(self.look.get("windows")), None
        if act.get("kind") == "part":
            p = self.part(i.get("part", ""))
        elif act.get("name") == "click" and i.get("x") is not None and i.get("y") is not None:
            at = self.to_global(i["x"], i["y"])
            w, p = win_at(self.look.get("windows"), *at) or w, self.part_at(*at)
        if w is not None and not any(x.get("id") == w.get("id") for x in g.get("windows") or []):
            return False
        return p is None or self.recheck(p).get("why") not in ("gone", "hidden")

    def altered(self, facts: list) -> bool:
        """Whether what goes with a held act (who gets it, what goes, how much) is no longer what the person was shown. The
        parts of the last look take what is there now, so the next question says that."""
        out = False
        for _, _, p in facts:
            r = self.recheck(p)
            now = r.get("part") or {}
            if r.get("why") == "gone":
                p["went"] = out = True
            elif now and (now.get("name") != p.get("name") or str(now.get("text") or "")[:200] != str(p.get("text") or "")[:200]):
                p.update(name=now.get("name", ""), text=now.get("text", ""))
                out = True
        return out

    @staticmethod
    def stretch(name: str):
        """Which stretch of a text is the name of a file in it, "1 attachment · Deck.pdf", as shares of its width."""
        for m in re.finditer(r"[^·•:|,;]+", name):
            if FILE.search(m.group(0)):
                a = m.start() + len(m.group(0)) - len(m.group(0).lstrip())
                whole = show.measure(name, 100, 1e6)[0] or 1
                return show.measure(name[:a], 100, 1e6)[0] / whole if a else 0.0, show.measure(name[:m.start() + len(m.group(0).rstrip())], 100, 1e6)[0] / whole
        return 0.0, 1.0

    def hold(self, act, aim: dict, question: str = "", what=None, final: bool = True) -> dict | None:
        """An act that cannot be taken back waits on the person, its place marked. None: go on, with the yes kept for
        exactly `what` (guard.fp()), to be spent by that act alone. When who gets it or what goes changes while it waits,
        the person is asked again about what is there now."""
        while True:
            answer, facts = self.put_to_person(act, aim, question)
            if answer != "changed" and not (answer in ("yes", "timeout") and self.altered(facts)):
                break
        name = aim.get("name", "")
        if answer in ("yes", "timeout"):
            self.approval = {"q": self.question_prefix + str(self.qn), "what": what}
            return None
        self.show.rest()
        if answer == "no":
            return self.result(act, "The person said no: it was not done. Do not try it again unless they ask.", no=True)
        if answer == "said":
            return self.result(act, "Not done: the person said something else instead of yes. Read it.", no=True, spoke=True)
        if answer == "acted":
            self.done_since_look = True
            self.speak(self.say("{name} is gone from the screen, so nothing was pressed.", name=name or self.app()))
            return self.result(act, "Not pressed by Hands: while the person was asked, %s went from the screen. They pressed it themselves or "
                                    "closed it. The new screenshot shows which; do not press it again." % (name or "it"), stale=True)
        return self.result(act, "Not done: Hands was stopped.", error=True)

    def put_to_person(self, act, aim: dict, question: str) -> tuple:
        """The question of a held act. -> (the answer, what the yes covers: self.facts())"""
        self.approval = None
        name = aim.get("name", "")
        corner = (aim["x"] + self.origin[0], aim["y"] + self.origin[1]) if "x" in aim else None
        facts = self.facts(corner, bool(guard.PAYS.search(name)))
        # The yes is for this act, with what the window says goes with it: who gets it, what goes, how much.
        under = [(*self.show.local(p).values(), *((0.0, 1.0) if n else self.stretch(str(p.get("name", "")))))
                 for n, _, p in facts if (not n or guard.WHO.match(n)) and not p.get("local_only") and self.show.local(p)]
        self.present({**aim, "finish": self.finishes(name, facts), "under": under}, now="hold")
        countdown = COUNTDOWN if conf_get("confirm") == "countdown" else 0   # anything else waits for the yes
        f = self.look.get("focused") or {}
        detail = " · ".join(x for x in (f.get("title", ""), self.app()) if x)
        box = [aim[k] for k in ("x", "y", "w", "h")] if "x" in aim else None
        where = {"output": self.output, "x": box[0], "y": box[1], "w": box[2], "h": box[3]} if box else {}
        answer = self.ask("irreversible", question or self.say("Press {name} in {app}?", name=name, app=self.app()), detail,
                          yes=self.say("{name} now", name=name), no=self.say("Not yet"), countdown=countdown, undo="never", name=name,
                          app=self.app(), facts=[[n, v] for n, v, _ in facts],
                          still=lambda: "gone" if not self.there(act) else "changed" if self.altered(facts) else "", **where)
        return answer, facts

    def spend(self, what) -> bool:
        """The yes kept by hold(), spent: True only when the act about to run is the one it was given to. Either
        way it is gone, so it never covers a later act."""
        ok = self.approval is not None and self.approval.get("what") == what
        self.approval = None
        return ok

    # --- An act, shown, checked, done ---

    def pace(self, how: str) -> float:
        """How long an act is shown before it happens. A command stands in the Core and is read there, so it has the time of
        a first act."""
        at = 0 if how == "command" or self.worked_in is None or self.worked_in != self.planned_focus() else 1
        return SHOWN.get(conf_get("speed", "normal"), SHOWN["normal"])[at] * LIGHT.get(how, 1.0) + WAY[at]

    def present(self, aim: dict, now: str = "reach", seconds: float = 0) -> None:
        n, of, after = self.place_in
        coming = [a for a in (self.aim(x, fresh=True) for x in after[:AHEAD]) if a and "x" in a]
        self.looks, self.coming = "", str(aim.get("says") or "")
        self.show.next(now, round(seconds * 1000), **aim, n=n, of=of, app=self.app(),
                       ahead=[{k: a[k] for k in ("how", "name", "x", "y", "w", "h", "finish") if k in a} for a in coming])
        self.set_state("working" if now == "reach" else None, aim.get("says") if now == "reach" else None, phase="act")

    def go_ahead(self, act, check, held: bool = False, question: str = ""):
        """An act from its plan to the moment it runs. check() says how it would run now: {"why": "" when its target is
        still the one planned on, "text": why not, for the engine, "fp": the act as it would run, "aim": what is shown of
        it}. When its target is not the one planned on, nothing is done and the engine is told to look again. One that
        can be taken back is shown for as long as the person's pace says, then checked again. One that cannot is put to the
        person, and runs only if what is about to run is what they said yes to; when the screen turned it into another (a
        renamed button) they are asked again about that one. -> None to go on, else the result."""
        c = self.checked = check()
        if c.get("why"):
            return self.stale(act, c.get("text", ""))
        if not held:
            aim = c.get("aim") or {}
            early = self.shown_early
            whole = seconds = self.pace(aim.get("how", ""))
            if early and early[0] == (act.get("kind"), act.get("name"), json.dumps(act.get("input"), sort_keys=True, default=str)):
                seconds = max(0.0, seconds - (time.monotonic() - early[1]))
            self.shown_early = None
            self.present(aim, seconds=seconds)
            self.watch(seconds)
            c = self.checked = check()
            for _ in range(FOLLOWS):            # the same thing in another place: the line comes in there, its whole time again
                if not c.get("follows"):
                    break
                self.show.now("missed")
                self.watch(0.13)
                self.see.follow(c["follows"]["id"], c["follows"])
                self.present(c.get("aim") or {}, seconds=whole)
                self.watch(whole)
                c = self.checked = check()
            if c.get("why"):
                self.show.now("missed")
                return self.stale(act, c.get("text", ""))
            self.show.now("act")
            return None
        self.shown_early = None
        for _ in range(ASKS):
            aim = c.get("aim") or {}
            if guard.ends_session(aim.get("name", ""), self.look.get("focused")):
                return self.refuse_session(act, aim.get("name", ""))
            stop = self.hold(act, aim, question or c.get("question", ""), what=c.get("fp"))
            if stop:
                return stop
            c = self.checked = check()
            if c.get("why") not in ("", None, "changed"):
                self.approval = None
                self.show.now("missed")
                return self.stale(act, c.get("text", "") + " The person's yes was for what was there before.")
            if self.spend(c.get("fp")):
                self.show.now("act")
                return None
        return self.stale(act, "The screen kept changing while the person was asked.")

    def stale(self, act, text: str) -> dict:
        return self.result(act, ("Not done: %s Nothing was done. Plan again from the new screenshot and parts." % text.strip()).replace("  ", " "),
                           error=True, stale=True)

    def did(self, act, words: str, kind: str, app: str = "", target: str = "", held: bool = False, text: str = "OK", line: str = "", **more) -> dict:
        """An act done: the record's line, what the shell counts and lists (line: in the person's language; none for one that
        changed nothing, as scrolling), and the result the engine reads."""
        t = self.rec.act(words, kind, app, target, **more)
        back = str(more.get("undo") or "").startswith("takumi ")
        if line:
            self.tally = {"n": self.tally["n"] + 1, "back": self.tally["back"] + back, "final": self.tally["final"] + bool(held)}
            self.log = self.log[1 - LOG:] + [{"t": json.dumps(t), "words": short(line, 90), "undo": back, "final": bool(held)}]
        self.show.now("done")
        self.done_since_look = True
        self.worked_in, self.coming = self.planned_focus(), ""
        return self.result(act, text, did=words)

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
        """The window that was in front in the look the engine acted on."""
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

    def _on_act(self, kind, detail=None) -> None:
        """act.py calls this before every injected act, each step of a drag too. Raising stops the act before anything is
        sent: a touch from the person stops Hands half way (looked at every tenth of a second)."""
        if self.stopping:
            raise Stopped
        if time.time() - self.touch_seen >= 0.1:
            self.touch_seen = time.time()
            if self.touched() or self.core and kind != "part":
                raise TookOver
        if kind != "part":
            self.own_times.append(now_ms())     # known here before it happens; the line in `own` is for the others
        if kind in ("keys", "type") and self.pinned is not None:
            # Keys and text go only to the window that was in front when the act was planned: checked before
            # every batch, so focus moving mid-sequence stops the rest.
            now = self.focus_now()
            if now is None or now.get("id") != self.pinned[0]:
                raise FocusMoved
            self.batches += 1

    # --- Never the end of the session, never a secret ---

    def refuse_session(self, act, what: str) -> dict:
        """Refused at once, with no question: the person is told in words, the engine that it was not done."""
        self.show.rest()
        self.speak(self.say("Hands does not end your session; do that yourself."))
        self.rec.write(refused=str(what)[:120], why="session")
        return self.result(act, "Refused, nothing done: %s would end the person's session (log out, power off, restart, "
                                "sleep or lock). Hands never does that, in any way; the person was told to do it "
                                "themselves. Do not try it another way." % what, error=True, refused=True)

    def refuse_secret(self, act, field: str, p=None) -> dict:
        box = self.show.local(p) if p and not p.get("local_only") else None
        self.show.rest()
        answer = self.ask("secret", self.say("Type your {field} yourself", field=field or self.say("password")),
                          self.app(), yes=self.say("Done"), no=self.say("Stop"), countdown=0, **({"output": self.output, **box} if box else {}))
        self.done_since_look = True
        if answer == "yes":
            return self.result(act, "Hands never types passwords, card numbers or codes. The person typed it themselves; go on.")
        return self.result(act, "Hands never types passwords, card numbers or codes, and the person did not type it. Stop and ask what to do.",
                           no=True, spoke=answer == "said")

    # --- What an act is about to touch ---

    def aim(self, act: dict, fresh: bool = False) -> dict | None:
        """What the person is shown of an act before it happens: {"how", "says", "name"} and, on this output, its place.
        None for one that touches nothing (a drawing, a look, a question)."""
        k, n, i = act.get("kind"), act.get("name"), act.get("input") or {}
        app = self.app()
        if k == "part":
            p = self.part(i.get("part", ""))
            if not p:
                return None
            if fresh:                               # one of the acts after this one: only while it is still there
                r = self.recheck(p)
                if r.get("why"):
                    return None
                p = r.get("part") or p
            return {**self.aim_part(n, p, i.get("text")), **self.why(i)}
        if k == "takumi":
            args = i.get("args") if isinstance(i.get("args"), list) else []
            line = " ".join(["takumi", *str(n).replace("_main", "").split("_", 1), *map(str, args)])
            return {"how": "command", "name": line, "says": self.titled(n, line, args)}
        if k != "computer":
            return None
        if n in ("click", "move", "scroll"):
            at = {}
            if i.get("x") is not None and i.get("y") is not None:
                gx, gy = self.to_global(i["x"], i["y"])
                at = {"x": gx - self.origin[0], "y": gy - self.origin[1], "w": 0, "h": 0}
                p = self.part_at(gx, gy) if n != "scroll" else None
                if p:
                    return self.aim_part("press" if n == "click" else "move", p, None)
            elif n == "click":
                gx, gy = self.hands.where()
                at = {"x": round(gx - self.origin[0]), "y": round(gy - self.origin[1]), "w": 0, "h": 0}
            says = {"click": self.say("Press here"), "move": self.say("Point here"), "scroll": self.say("Scroll in {app}", app=app)}[n]
            return {"how": n, "name": str(i.get("final") or ""), "says": says, **self.why(i), **at}
        if n == "drag":
            path = [p for p in i.get("path") or [] if isinstance(p, (list, tuple)) and len(p) == 2]
            if len(path) < 2:
                return None
            (x, y), (x2, y2) = self.to_local(*path[0]), self.to_local(*path[-1])
            a, b = (self.part_at(*self.to_global(*path[at])) for at in (0, -1))
            names = [str((p or {}).get("name", "")) for p in (a, b)]
            says = self.say("Move {name} to {place}", name=names[0], place=names[1]) if all(names) else self.say("Move it in {app}", app=app)
            return {"how": "drag", "name": "", "says": says, **self.why(i), "x": x, "y": y, "w": 0, "h": 0, "x2": x2, "y2": y2}
        if n in ("keys", "type"):
            p = self.focused_part()
            box = self.show.local(p) if p and not p.get("local_only") else None
            if n == "keys":
                return {"how": "keys", "name": str(i.get("combo", "")), "says": self.say("Press {name}", name=str(i.get("combo", ""))), **(box or {})}
            return {"how": "type", "name": str((p or {}).get("name", "")), "says": self.say("Write in {name}", name=str((p or {}).get("name", "")) or app),
                    "text": str(i.get("text", ""))[:280], **(box or {})}
        return None

    def why(self, i: dict) -> dict:
        """What the engine says an act is for: which of the person's own words ("serves"), and the words that finish the
        thing's name on the screen ("finish"). Words the person did not say are nobody's words."""
        out, asked = {}, said.plain(self.asked)
        words = " ".join(str(i.get("serves") or "").split())
        if words and said.plain(words) in asked:
            out["serves"] = words[:120]
        finish = " ".join(str(i.get("finish") or "").split()).strip("“”\"'")
        if finish and len(finish) <= 40:
            out["finish"] = finish
        return out

    def aim_part(self, how: str, p: dict, text) -> dict:
        name = str(p.get("name", "")) or str(p.get("role", "")) or str(p.get("id"))
        chosen = str(p.get("role", "")) in CHOSEN
        says = {"press": self.say("Choose {name}", name=name) if chosen else self.say("Press {name}", name=name),
                "fill": self.say("Write in {name}", name=name), "choose": self.say("Choose {name}", name=text or ""),
                "move": self.say("Point at {name}", name=name)}.get(how, name)
        box = self.show.local(p) if not p.get("local_only") else None
        aim = {"how": how, "name": name, "role": str(p.get("role", "")), "says": says, **(box or {})}
        if text is not None and how in ("fill", "choose"):
            aim["text"] = str(text)[:280]
        return aim

    def titled(self, tool: str, line: str, args: list) -> str:
        """A command as a person says it, its own title or summary in their language, and what it is given."""
        e = self.manifest.get(tool) or {}
        what = str(e.get("title") or e.get("summary") or "").strip().rstrip(".")
        return short(" · ".join([self.say(what), *([" ".join(map(str, args))] if args else [])]), 90) if what else line

    # --- Doing ---

    @staticmethod
    def result(act, text: str = "", error: bool = False, image=None, **more) -> dict:
        r = {"id": act["id"], "text": text, "error": error, "image": image, **more}
        if act.get("toolset"):
            r["toolset"] = True
        if act.get("call"):
            r["call"] = act["call"]
        return r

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
            if k == "task":
                if self.name_task(act.get("input") or {}):
                    self.set_state(phase=self.phase)
                return self.result(act, "Shown.")
            if k == "ask":
                return self.do_ask(act)
            if k == "takumi":
                return self.do_takumi(act)
            if k == "teach":
                return self.do_teach(act)
        except (TookOver, Spoke, Stopped) as e:
            if not isinstance(e, TookOver):
                self.show.rest()
            sent = self.sent()
            if isinstance(e, Stopped):
                return self.result(act, "Not done: Hands was stopped." + sent, error=True)
            if isinstance(e, Spoke):
                return self.result(act, "Not done: the person said something new first.%s Read it, then plan again from the new screenshot "
                                        "and parts." % sent, error=True, spoke=True)
            return self.result(act, "Not done: the person took over in the middle of it.%s Plan again from the new screenshot and parts." % sent,
                               error=True, took_over=True)
        except FocusMoved:
            self.show.now("missed")
            return self.result(act, "Not done: the window in front changed before the keys were sent, so they would have "
                                    "gone to another window.%s Plan again from the new screenshot and parts." % (self.sent() or " Nothing of it was sent."),
                               error=True, stale=True)
        except Exception as e:  # an act that breaks is told to the engine, never the end of Hands
            self.show.now("missed")
            if type(e).__name__ == "Unavailable":   # act.Unavailable: no pointer device here, no wtype
                if not self.unavailable_said:
                    self.unavailable_said = True
                    self.speak(self.say("{why}. Hands carries on with the apps' named parts and keys.", why=str(e).rstrip(".")))
                return self.result(act, "%s. Use the named parts (part_press, part_fill, part_choose) and keys instead." % str(e).rstrip("."), error=True)
            traceback.print_exc()
            return self.result(act, "It did not work: %s" % e, error=True)
        finally:
            self.pinned, self.approval = None, None
        return self.result(act, "There is no such tool.", error=True)

    def sent(self) -> str:
        if not self.batches:
            return ""
        self.done_since_look = True
        return " %d batch%s of it had gone out before; nothing more was sent." % (self.batches, "" if self.batches == 1 else "es")

    def name_task(self, i: dict) -> bool:
        """What Hands is doing: a name for the whole of it, the parts of what was asked in the person's own words, and the one
        it is on now. -> whether that is news"""
        before = (self.task, self.parts_asked, self.at)
        self.task = short(i.get("name"), 48).rstrip(".") or self.task
        parts = i.get("parts")
        parts = [short(p, 120).rstrip(" .,;") for p in parts if str(p).strip()][:5] if isinstance(parts, list) else []
        if parts and parts != self.parts_asked:
            self.parts_asked, self.at = parts, 0
        now = i.get("now")
        if self.parts_asked and isinstance(now, (int, float)) and not isinstance(now, bool):
            self.at = min(len(self.parts_asked) - 1, max(0, int(now) - 1))
        return before != (self.task, self.parts_asked, self.at)

    def ask_anew(self, text: str) -> None:
        """The person asked for something: their words are what the Core shows until the engine says what it takes them for."""
        self.asked = short(re.sub(r"^\([^)]*\) ", "", text), 400)
        self.parts_asked, self.at = [], 0

    def do_ask(self, act: dict) -> dict:
        i = act.get("input") or {}
        question = str(i.get("question", "")).strip()
        if not question:
            return self.result(act, "What is the question?", error=True)
        options = [short(o, 60) for o in i.get("options") or [] if str(o).strip()][:4]
        self.show.rest()
        answer = self.ask("choice", question[:400], self.app(), no=self.say("Skip"), options=options if len(options) > 1 else [])
        if answer == "chosen":
            return self.result(act, "The person chose: %s" % self.chosen)
        if answer == "said":
            return self.result(act, "The person answered in their own words; they come with this.", spoke=True, asked=True)
        if answer == "no":
            return self.result(act, "The person would rather not say. Go on without it if you can, or stop and say what is missing.")
        return self.result(act, "Not answered: Hands was stopped.", error=True)

    def do_computer(self, act: dict) -> dict:
        n, i = act["name"], act.get("input") or {}
        app = self.app()
        if n == "screenshot":
            seen = self.look_now()
            return self.result(act, seen["text"], image=seen["picture"])
        if n == "zoom":
            return self.do_zoom(act)
        if n == "cursor":
            x, y = self.to_shot(*self.hands.where())
            return self.result(act, "X=%d, Y=%d" % (x, y))
        if n == "wait":
            asked = float(i.get("seconds", 1) or 1)
            self.set_state("working", self.say("Waiting"), phase="look")
            self.watch(min(asked, 10))
            self.done_since_look = True
            return self.result(act, "OK" if asked <= 10 else "Waited 10 seconds, the most in one go. Wait again if it needs longer.")
        if n == "unsupported":
            return self.result(act, "Hands cannot do %s; use another action." % i.get("member", "that"), error=True)
        have_xy = i.get("x") is not None and i.get("y") is not None
        gx, gy = self.to_global(i["x"], i["y"]) if have_xy else self.hands.where()
        note = " Modifier keys were not held: Hands cannot hold them during a press." if i.get("mods") else ""
        aim = self.aim(act) or {}
        if n == "click" and i.get("final") and not have_xy:
            return self.result(act, "Say where it is: x and y.", error=True)
        if n == "click":
            target = self.part_at(gx, gy)
            name = str((target or {}).get("name", "")) or short(i.get("final"), 40)
            if guard.ends_session(name, self.look.get("focused")):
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
                shown = {**self.aim_part("press", fresh, None), **self.why(i)} if fresh is not None else {**aim, "name": name}
                return {"why": code, "text": self.part_why(code, target or {}, fresh), "aim": shown,
                        "fp": guard.fp("click", under.get("id"), gx, gy, button, count, (fresh or {}).get("role", ""), now)}
            held = bool(name and guard.IRREVERSIBLE.search(name)) or bool(i.get("final"))
            stop = self.go_ahead(act, check, held)
            if stop:
                return stop
            name = str(self.checked["aim"].get("name") or name) if target is not None and target.get("name") else name   # renamed and asked again
            if have_xy:
                self.hands.press(gx, gy, button=button, count=count)
            else:
                self.hands.press(button=button, count=count)
            sx, sy = self.to_shot(gx, gy)
            return self.did(act, "Hands pressed %s in %s" % (name, app) if name else "Hands clicked at %d, %d in %s" % (sx, sy, app),
                            "pointer", app, name, held=held, text="OK" + note,
                            line=self.say("Pressed {name} in {app}", name=name, app=app) if name else self.say("Pressed in {app}", app=app))
        if n in ("move", "scroll", "drag"):
            path = [p for p in i.get("path") or [] if isinstance(p, (list, tuple)) and len(p) == 2]
            if n == "drag" and len(path) < 2:
                return self.result(act, "A drag needs where it starts and where it ends.", error=True)
            ends = [self.to_global(*path[0]), self.to_global(*path[-1])] if n == "drag" else [(gx, gy)] if have_xy else []

            def check():
                g = self.glance()
                why = next((w for w in (self.point_moved(g, *p) for p in ends) if w), "")
                return {"why": "window" if why else "", "text": why, "aim": aim}
            stop = self.go_ahead(act, check)
            if stop:
                return stop
            if n == "drag":
                self.hands.drag(*ends[0], *ends[1])
                return self.did(act, "Hands dragged in %s" % app, "pointer", app, text="OK" + note, line=self.say("Dragged in {app}", app=app))
            if have_xy:
                self.hands.move(gx, gy)
            if n == "move":
                self.show.now("done")
                self.done_since_look = True
                return self.result(act, "OK")
            self.hands.scroll(int(i.get("dx", 0)), int(i.get("dy", 0)))
            return self.did(act, "Hands scrolled in %s" % app, "pointer", app, text="OK" + note)
        if n == "keys":
            combo = str(i.get("combo", "")).strip()
            if not combo:
                return self.result(act, "Which keys?", error=True)
            if guard.ends_session_keys(combo, self.session_keys):
                return self.refuse_session(act, combo)
            repeat = max(1, min(int(i.get("repeat", 1) or 1), 50))
            focus = self.focused_part()
            name, question = self.sends(combo, focus)
            what = guard.fp("keys", combo, repeat, self.planned_focus())
            stop = self.go_ahead(act, lambda: self.check_focus(what, {**aim, "name": name or combo}), bool(name), question)
            if stop:
                return stop
            self.hands.keys(" ".join([combo] * repeat))   # sent in batches: the window in front is checked before each
            return self.did(act, "Hands pressed %s in %s" % (combo, app), "keys", app, combo, held=bool(name),
                            line=self.say("Pressed {name} in {app}", name=combo, app=app))
        if n == "type":
            text = str(i.get("text", ""))
            focus = self.focused_part()
            if guard.secret_part(focus) or guard.card(text):
                return self.refuse_secret(act, str((focus or {}).get("name", "")), focus)
            if guard.SESSION_SHELL.search(text):
                return self.refuse_session(act, "typing “%s”" % guard.SESSION_SHELL.search(text).group(0).strip())
            lines = text.endswith("\n") and guard.COMPOSE.search(self.window_words()) or "\n" in text and guard.CHATS.search(self.window_words())
            what = guard.fp("type", guard.digest(text), self.planned_focus())
            stop = self.go_ahead(act, lambda: self.check_focus(what, {**aim, "name": self.say("Enter") if lines else aim.get("name", "")}), bool(lines),
                                 self.say("Type and send it in {app}?", app=app))
            if stop:
                return stop
            where = str((focus or {}).get("name", ""))
            self.hands.type_text(text)
            return self.did(act, "Hands typed “%s”%s in %s" % (short(text), " into " + where if where else "", app), "type", app, where, held=bool(lines),
                            line=self.say("Typed into {name} in {app}", name=where, app=app) if where else self.say("Typed in {app}", app=app))
        return self.result(act, "Hands cannot do %s." % n, error=True)

    def sends(self, combo: str, focus) -> tuple:
        """Whether keys send, pay or delete where they would go: (the name of what they press, the question), else ("", "")."""
        low, name = combo.lower().replace(" ", ""), str((focus or {}).get("name", ""))
        window = self.window_words()
        on_it = bool(focus and guard.IRREVERSIBLE.search(name))
        if low in guard.SEND_KEYS and (guard.COMPOSE.search(window) or on_it):
            return combo, self.say("Press {keys} in {app}? It sends.", keys=combo, app=self.app())
        if low in ("return", "enter", "kp_enter", "space") and on_it:
            return name, ""
        # In a chat, Enter alone sends what is written.
        if low in ("return", "enter", "kp_enter") and guard.CHATS.search(window) and (focus is None or focus.get("role") in FIELDS
                                                                                       or "editable" in (focus.get("states") or [])):
            return combo, self.say("Press {keys} in {app}? It sends.", keys=combo, app=self.app())
        return "", ""

    def check_focus(self, what: str, aim: dict) -> dict:
        """For keys and text: still the window in front that was in front when they were planned."""
        now = self.focus_now()
        if now is None or now.get("id") != self.planned_focus():
            return {"why": "window", "text": "the window in front changed since the look."}
        return {"why": "", "fp": what, "aim": aim}

    def do_zoom(self, act: dict) -> dict:
        """A part of the screen closer up: an engine reads small print there it could not in the whole."""
        box = (act.get("input") or {}).get("box") or []
        if self.sees == "names" or self.blind:
            return self.result(act, "There is no picture to look at closer.", error=True)
        try:
            (x0, y0), (x1, y1) = self.to_local(box[0], box[1]), self.to_local(box[2], box[3])
            picture = self.see.closer((min(x0, x1), min(y0, y1), abs(x1 - x0), abs(y1 - y0)), getattr(self.adapter, "limits", None) or models.LIMITS)
        except Exception as e:
            return self.result(act, "It could not be looked at closer: %s" % e, error=True)
        self.seen = {**self.seen, "n": self.seen["n"] + 1, "at": now_ms(), "to": self.who()}
        return self.result(act, "The part of the screen you asked for, closer up. Places still count in the whole screenshot.", image=picture)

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
            if guard.secret_part(p) or text and guard.card(text):
                return self.refuse_secret(act, name, p)
            if text and guard.SESSION_SHELL.search(str(text)):
                return self.refuse_session(act, "filling in “%s”" % guard.SESSION_SHELL.search(str(text)).group(0).strip())
        elif how in ("press", "choose"):
            # A combo box's choice is a setting ("Sleep" when the lid closes); a menu's is an act.
            focused = self.look.get("focused")
            if guard.ends_session(name if how == "press" else "", focused) or \
                    (how == "choose" and str(p.get("role", "")) in guard.MENUS and guard.ends_session(text, focused)):
                return self.refuse_session(act, name if how == "press" else str(text))
            reads = name if how == "press" else "%s %s" % (name, text or "")
            held = bool(guard.IRREVERSIBLE.search(reads))

        def check():
            g = self.glance()
            why = self.window_moved(g)
            if why:
                return {"why": "window", "text": why}
            r = self.recheck(p)
            fresh = r.get("part") or p
            now = str(fresh.get("name", "")) or pid
            return {"why": r.get("why", ""), "text": self.part_why(r.get("why", ""), p, fresh), "follows": fresh if r.get("why") == "moved" else None,
                    "aim": {**self.aim_part(how, fresh, text), **self.why(act["input"]), "name": now if how != "choose" else str(text or now)},
                    "fp": guard.fp("part", how, pid, fresh.get("role", ""), fresh.get("name", ""), guard.digest(text))}
        stop = self.go_ahead(act, check, held)
        if stop:
            return stop
        if how == "press":
            name = str(self.checked["aim"].get("name") or name)   # renamed and asked again: the record says what it pressed
        if not self.hands.part(pid, action=how, text=None if text is None else str(text)):
            self.show.now("missed")
            return self.result(act, "Part %s (%s) could not be %s; try the pointer." % (pid, name, {"press": "pressed", "fill": "filled", "choose": "chosen"}.get(how, how)), error=True)
        words = {"press": "Hands pressed %s in %s" % (name, app), "fill": "Hands typed “%s” into %s in %s" % (short(text), name, app)}.get(
            how, "Hands chose %s in %s in %s" % (text, name, app))
        line = {"press": self.say("Pressed {name} in {app}", name=name, app=app), "fill": self.say("Typed into {name} in {app}", name=name, app=app)}.get(
            how, self.say("Chose {option} in {app}", option=text, app=app))
        return self.did(act, words, "part", app, name, held=held, line=line)

    # --- Teaching ---

    def do_teach(self, act: dict) -> dict:
        """A step shown, not done: the place marked and why, then Hands waits until the person has done it."""
        i = act.get("input") or {}
        why = str(i.get("why", "")).strip()
        if not why:
            return self.result(act, "Explain the step before showing the target.", error=True)
        p = self.part(i.get("part", "")) if i.get("part") else None
        if p and p.get("local_only"):
            if i.get("x") is None or i.get("y") is None:
                return self.result(act, "Screen position unknown. Teach using the screenshot's x and y.", error=True)
            p = None
        box = self.show.local(p) if p else None
        if not box:
            if i.get("x") is None or i.get("y") is None:
                return self.result(act, "Say where to press: a part's id, or x and y.", error=True)
            x, y = self.to_local(i["x"], i["y"])
            box = {"x": x - 22, "y": y - 22, "w": 44, "h": 44}
        do = str(i.get("do") or "press")
        # The person may do it as soon as the mark appears, so what is there now is kept first.
        self.fresh_start()
        self.lesson = {"part": p, "box": box, "do": do, "at": now_ms(), "before": self.sign(p)}
        if p is None:
            self.lesson["ground"] = self.screen_now()
        verb = {"press": self.say("Press"), "type": self.say("Type in"), "choose": self.say("Choose in"), "drag": self.say("Drag")}.get(do, "")
        with self.show.lock:                    # the mark and its words arrive together
            self.show.items["t"] = {"id": "t", "kind": "teach", "output": self.show.output, "do": do, "at": now_ms(), **box,
                                    **self.show.held(tuple(box.values()) if p else (box["x"] + 22, box["y"] + 22, 0, 0), {"before": verb}),
                                    "win": dict(self.show.window) if self.show.window else None}
            placed = self.show.words(why[:400], tuple(box.values()), color=conf_get("words", "ink"), line=True, id="w")
            if placed is None:
                self.show.write()
        self.speak(why)
        return self.result(act, "Shown; the person has not done it yet.", teach=True)

    def sign(self, p) -> tuple:
        """What changes when a step is done: the windows, the one in front and its title, and the taught part itself."""
        g = self.glance() or {}
        wins = g.get("windows") or []
        front = focused_of(wins) or {}
        part = ()
        if p:
            r = self.recheck(p)
            now = r.get("part") or {}
            part = (r.get("why"), now.get("name"), tuple(s for s in now.get("states") or [] if s != "focused"), now.get("text"))
        return (tuple(sorted(str(w.get("id")) for w in wins)), front.get("id"), front.get("title"), part)

    def screen_now(self):
        try:
            return Ground.read(self.see.picture_now(), *self.show.size)
        except Exception:
            return None

    def step_done(self) -> bool:
        """Whether what is there is no longer what was there when the step was shown."""
        t = self.lesson
        if self.sign(t["part"]) != t["before"]:
            return True
        if t["part"] is None and t.get("ground") and self.show.window:
            now, w = self.screen_now(), self.show.window
            if now is None:
                return False
            box = tuple(w[k] for k in ("x", "y", "w", "h"))
            return now.changed(t["ground"], box) > 0.03
        return False

    def wait_for_step(self) -> tuple[list, str]:
        """Waits until the person has done the step taught, asks for the next, or says something. What they did is seen on
        the screen itself, once there was input from them; a pointer that only moved is no step done.
        -> (what they said, "done", "next" or "")"""
        self.set_state("waiting", self.step, teaching=True)
        heard, how = [], ""
        self.pending_touch = []
        self.goes = self.waits = False
        pressed = active = looked = changed = 0.0
        text, again = None, time.monotonic() + SHOW_AGAIN
        while not self.stopping and not how:
            if self.locked():
                self.stop("locked")
                break
            heard = self.hear()
            if heard:
                break
            if self.goes:
                how = "next"
                break
            now = time.monotonic()
            for t, what in self.read_touched():
                if t > self.lesson["at"] and what not in ("0", "-"):
                    active = now
                    if what == "press":                 # a source that saw the press itself
                        pressed = pressed or now
            if self.seat:
                active = now
            if again and now > again:               # nothing yet: the line comes in once more, in case it was missed
                again = 0
                with self.show.lock:
                    if "t" in self.show.items:
                        self.show.items["t"]["at"] = now_ms()
                        self.show.write()
            if pressed and now - pressed > 0.8:
                how = "done"
                break
            if active and now - looked >= 0.4:
                looked = now
                if self.step_done():
                    if self.lesson["do"] == "type":     # done once nothing more was typed for a moment
                        seen = self.sign(self.lesson["part"])
                        changed, text = (changed, text) if seen == text and changed else (now, seen)
                        how = "done" if now - changed > 1.5 else ""
                    else:
                        how = "done"
            if not active and time.time() - self.last_heard > self.idle:
                self.stop("idle")
                break
            time.sleep(0.1)
        self.show.drop("t", "w")
        self.lesson = {}
        self.goes = self.waits = False
        self.fresh_start()
        self.done_since_look = True
        if not self.stopping:
            self.set_state("working", self.say("Looking…"), phase="look")
        return heard, how

    # --- Drawing ---

    def spot(self, i: dict, part: str = "part", x: str = "x", y: str = "y", size: float = 0):
        """The box a drawing is about, on this output: a named part's, or the point given. None when neither is there."""
        p = self.part(i.get(part)) if i.get(part) else None
        if p is not None and not p.get("local_only"):
            r = self.recheck(p)
            box = self.show.local(r.get("part") or p) if r.get("why") in ("", "changed", "moved") else None
            if box:
                return tuple(box.values())
        if i.get(x) is not None and i.get(y) is not None:
            lx, ly = self.to_local(i[x], i[y])
            return (lx - size / 2, ly - size / 2, size, size)
        return None

    def do_draw(self, act: dict) -> dict:
        n, i = act["name"], act.get("input") or {}
        num = lambda k, d=0: float(i.get(k, d) or 0)  # noqa: E731
        ident = re.sub(r"[^\w-]", "", str(i.get("id") or ""))[:24]
        ident = "" if ident in ("next", "look", "t", "l", "w") else ident
        lost = self.result(act, "Say what it is about: a part's id from the newest list, or x and y.", error=True)
        if n == "words":
            text = str(i.get("text", "")).strip()[:400]
            if not text:
                return self.result(act, "Which words?", error=True)
            near = self.spot(i, size=8)
            if near is None:
                self.speak(text)
                return self.result(act, "Said in the Core: they are about no place.")
            size = min(28, max(13, num("size", show.SIZE) or show.SIZE))
            d = self.show.words(text, near, size, str(i.get("color") or conf_get("words", "ink")), **({"id": ident} if ident else {}))
            self.rec.write(words=text)
            if d is None:
                self.speak(text)
                return self.result(act, "There was no room beside it; the words are in the Core.")
        elif n == "notes":
            notes = [x for x in i.get("notes") or [] if isinstance(x, dict) and str(x.get("text", "")).strip()][:8]
            spots = [(x, self.spot(x, size=8)) for x in notes]
            if not notes or any(s is None for _, s in spots):
                return lost
            said = [str(x["text"]).strip()[:200] for x in notes]
            drawn = self.show.notes(list(zip(said, (near for _, near in spots))))
            self.rec.write(words="\n".join(said))
            if not drawn:
                self.speak("\n".join(said))
                return self.result(act, "There was no room beside them; the notes are in the Core.")
            d = drawn[0].split("-")[0]
        elif n == "label":
            near, text = self.spot(i, size=0), str(i.get("text", "")).strip()[:120]
            if near is None or not text:
                return lost
            held = self.show.held(near, text)
            share = i.get("share")
            if held.get("tail") or isinstance(share, (int, float)):
                x, y, w, h = map(round, near)
                more = {"share": min(1.0, max(0.0, float(share))), "x": x, "y": y, "w": w, "h": h} if isinstance(share, (int, float)) else {}
                d = self.show.put({"id": ident, "kind": "label", "text": text, **more, **held})
            else:                               # no room on its own line: beside it
                d = self.show.words(text, near, 15, "accent", line=True, **({"id": ident} if ident else {}))
                if d is None:
                    return self.result(act, "There was no room for it.", error=True)
        elif n == "mark":
            near = self.spot(i, size=2 * max(8.0, num("r", 24) / self.scale))
            if near is None:
                return lost
            d = self.show.put({"id": ident, "kind": "mark", **self.show.held(near, whole=not i.get("part"))})
        elif n == "arrow":
            a, b = self.spot(i), self.spot(i, "to_part", "x2", "y2")
            if a is None or b is None:
                return self.result(act, "An arrow needs where it starts and where it ends: parts, or x, y, x2 and y2.", error=True)
            d = self.show.put({"id": ident, "kind": "arrow", "hold": self.show.held(a)["hold"], "hold2": self.show.held(b)["hold"]})
        elif n == "list":
            rows = [short(r, 90) for r in i.get("rows") or [] if str(r).strip()][:8]
            if not rows:
                return self.result(act, "A list needs rows.", error=True)
            self.show.plan(short(i.get("title"), 60), rows, self.spot(i, size=8))
            return self.result(act, "Shown as l, its first row the one being worked on.")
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
                    boxes.append({"x": x, "y": y, "w": round((b.get("w") or 0) / self.scale), "h": round((b.get("h") or 0) / self.scale)})
            if not strokes and not boxes:
                return self.result(act, "A sketch needs a stroke of two points or more, or a box.", error=True)
            d = self.show.put({"id": ident, "kind": "sketch", "strokes": strokes, "boxes": boxes, "color": i.get("color") if i.get("color") in ("accent", "ink") else "accent"})
        elif n == "tick":
            row = i.get("row")
            if not isinstance(row, int) or not self.show.tick(row):
                return self.result(act, "There is no such row to tick.", error=True)
            return self.result(act, "Ticked.")
        elif n == "clear":
            self.show.clear(i.get("ids") or [])
            return self.result(act, "Cleared.")
        else:
            return self.result(act, "There is no drawing called %s." % n, error=True)
        return self.result(act, "Drawn as %s." % d)

    # --- Takumi's commands ---

    def load_manifest(self) -> None:
        rc, out = bridge("manifest", timeout=60)
        try:
            entries = json.loads(out) if rc == 0 else []
        except ValueError:
            entries = []
        write_atomic(self.manifest_path, json.dumps(entries))
        self.manifest = {"%s_%s" % (e.get("group"), e.get("name")): e for e in entries if isinstance(e, dict)}

    def do_takumi(self, act: dict) -> dict:
        args = (act.get("input") or {}).get("args") if isinstance(act.get("input"), dict) else []
        args = args if isinstance(args, list) else []
        if guard.ends_session_tool(str(act.get("name", "")), args):
            return self.refuse_session(act, "takumi " + str(act.get("name", "")).replace("_main", "").replace("_", " ", 1) + "".join(" %s" % a for a in args))
        rc, out = bridge("check", act["name"], self.manifest_path, stdin=json.dumps(act.get("input") or {}))
        try:
            call = json.loads(out)
        except ValueError:
            return self.result(act, "There is no tool called %s." % act["name"], error=True)
        if call.get("why"):
            return self.result(act, call["why"], error=True)
        line, risk = call.get("line", ""), int(call.get("risk", 0))
        aim = {"how": "command", "name": line, "says": self.titled(act["name"], line, args)}
        if risk >= 1:
            goes = call.get("goes") or {}
            self.show.rest()
            answer = self.ask("risk", self.say("Run {line}?", line=line), call.get("summary", ""),
                              yes=self.say("Run"), no=self.say("Skip"), countdown=0, risk=risk,
                              undo=goes.get("how", ""), stays=goes.get("stays", ""), sudo=bool(call.get("sudo")))
            if answer == "said":
                return self.result(act, "The person said something else instead of yes: %s was not run. Read it." % line, no=True, spoke=True)
            if answer != "yes":
                return self.result(act, "The person said no: %s was not run." % line)
            if call.get("interactive") or call.get("sudo"):
                bridge("terminal", stdin=json.dumps(call), timeout=10)
                return self.did(act, "Hands opened %s in a terminal" % line, "command", "", line, ran=line, line=line,
                                text="Opened in a terminal window, where it can ask the person what it needs.")
            self.present(aim, now="act")
        else:
            stop = self.go_ahead(act, lambda: {"why": "", "aim": aim})
            if stop:
                return stop
        rc, out = bridge("run", self.manifest_path, stdin=json.dumps(call), timeout=150)
        try:
            res = json.loads(out)
        except ValueError:
            res = {"status": rc or 1, "out": "", "undo": "", "undo_argv": []}
        status, told = int(res.get("status", 1)), str(res.get("out", "")).strip()
        kept = {"ran": line, "status": status, "undo": res.get("undo", ""), "stays": res.get("stays", ""), "undo_argv": res.get("undo_argv") or []}
        if status == 0:
            return self.did(act, "Hands ran %s" % line, "command", "", line, text=told or "Done; it printed nothing.",
                            line=told.split("\n")[0] if told and len(told) < 200 else line, **kept)
        self.rec.act("Hands ran %s" % line, "command", "", line, **kept)
        self.show.now("missed")
        self.done_since_look = True
        if status == 124:
            return self.result(act, "It did not finish within two minutes and was stopped." + (" It said: " + told if told else ""), error=True)
        return self.result(act, "It did not work (exit status %d)." % status + (" It said: " + told if told else ""), error=True)

    # --- The loop ---

    def model_turn(self):
        """The engine's next answer, asked for in a thread, so that a stop, a word or a touch from the person is never kept
        waiting (Spoke, TookOver, Stopped): the answer is dropped then. What it says it is doing, and its first act, show
        while the rest is still being written. -> the answer, None when there is none (said in the Core)"""
        box: dict = {}
        coming = Coming()

        def go():
            try:
                box["turn"] = self.adapter.turn(coming)
            except Exception as e:
                box["error"] = e
                traceback.print_exc()

        t = threading.Thread(target=go, daemon=True)
        self.shown_early = None
        t.start()
        shown = ("", "", {})
        try:
            while t.is_alive():
                t.join(0.03)
                self.watch(0)
                now = (coming.doing, coming.said, coming.task)
                if now != shown:
                    shown = now
                    self.name_task(coming.task)
                    self.words = coming.said.strip()[:1200] or self.words
                    if coming.said:
                        self.looked_enough()
                    self.set_state("working", coming.doing.strip().split("\n")[-1][:120] or None, phase="think")
                if coming.first is not None and self.shown_early is None:
                    act = coming.first
                    aim = self.aim(act)
                    self.shown_early = ((act.get("kind"), act.get("name"), json.dumps(act.get("input"), sort_keys=True, default=str)), time.monotonic())
                    if aim:
                        self.place_in = (1, 1, [])
                        self.present(aim, seconds=self.pace(aim["how"]))
        except (TookOver, Spoke, Stopped) as e:
            if not isinstance(e, TookOver):
                self.show.rest()
            if hasattr(self.adapter, "cancel"):
                self.adapter.cancel()
                self.dropped = t                # it ends by itself; begin() waits for that, the person never does
            raise
        finally:
            self.looked_enough()
        turn = box.get("turn")
        if turn is None:
            self.wrong = True
            self.speak(self.say("The engine stopped answering. Say it again to try once more."))
            return None
        if turn.stop == "error":
            self.trouble(turn)
            return None
        if turn.stop == "refusal":
            self.speak(self.say("{who} declined that.", who=self.who()))
            return None
        if turn.stop == "length":
            self.speak(self.say("The answer was cut off, so nothing of it was done. Say it again, in fewer steps."))
            return None
        return turn

    def begin(self, text: str) -> None:
        """New words for the engine, with the screen as it is now. An answer that was dropped has ended first: its thread
        still tidies up after itself. One that will not end is left behind, with an engine of its own for what follows."""
        t, self.dropped = self.dropped, None
        end = time.monotonic() + LETS_GO
        while t is not None and t.is_alive() and not self.stopping:
            if time.monotonic() > end:
                self.renew()
                break
            t.join(0.05)
        if self.adapter is not None and not self.stopping:
            self.adapter.begin(text, self.look_now())

    def who(self) -> str:
        return {"anthropic": "Claude", "claude": "Claude Code", "codex": "Codex"}.get(self.engine_name, "OpenAI")

    def trouble(self, turn) -> None:
        self.wrong = True
        if self.engine_name in ("claude", "codex"):
            self.speak(self.say(turn.message, who=self.who()))
            return
        who = "Anthropic" if self.engine_name == "anthropic" else "OpenAI"
        s = turn.status
        if s == 0:
            self.speak(self.say("Could not reach {who}. Check the internet connection.", who=who))
        elif s in (401, 403):
            self.speak(self.say("{who} did not accept the key. Run takumi hands setup {engine}.", who=who, engine=self.engine_name or "anthropic"))
            self.unready = "key"        # read again with the next instruction: by then it may be another
        elif s == 404:
            self.speak(self.say("{who} has no model {model} for this key.", who=who, model=self.model))
        elif s == 429:
            self.speak(self.say("{who} says too many requests for now, or the account is out of credit. Try again in a minute.", who=who))
        elif s >= 500:
            self.speak(self.say("{who} is busy. Try again in a minute.", who=who))
        else:
            msg = (turn.message or "")[:200]
            self.speak(self.say("{who} answered with an error: {message}", who=who, message=msg) if msg
                       else self.say("{who} answered with an error.", who=who))

    def do_acts(self, turn) -> tuple[list, list]:
        """Every act of an answer, in order, until one is not done; each gets its result. -> (results, what was said)"""
        results, heard, abort, taught = [], [], "", None
        # Inspect the whole answer first. A proposed press can come before
        # the instruction that tells the person to press it themselves.
        guide = next((i for i, a in enumerate(turn.acts) if a.get("kind") == "teach"), None)
        seen_acts = [a for a in turn.acts if a.get("kind") in ("computer", "part", "takumi")]
        group_no = set()

        def hears(new) -> str:
            heard.extend(new)
            return "Not done: the person said something new first. Read it, then plan again from the new screenshot and parts."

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
                annotation = act.get("kind") == "task" or act.get("kind") == "draw" and act.get("name") in ("arrow", "label", "list", "tick", "sketch")
                if not annotation:
                    results.append(self.result(act, "Not done: show just one step and let the person act.", error=True))
                    continue
            if not abort and not taught:
                # What the person said or did while an act ran comes before the next one.
                new = self.hear()
                if new:
                    abort = hears(new)
                elif self.waits or self.touched():
                    heard += self.pause()
                    abort = "Not done: Hands was stopped." if self.stopping else \
                        "Not done: the person took over for a moment. Plan again from the new screenshot and parts."
                elif self.stopping:
                    abort = "Not done: Hands was stopped."
            if not abort and act.get("call") in group_no:
                abort = "Not done: the person said no."
            if abort:
                results.append(self.result(act, abort, error=True))
                continue
            if act.get("checks"):   # OpenAI's own safety checks, put to the person
                msg = "; ".join(str(c.get("message", "")) for c in act["checks"] if isinstance(c, dict))
                answer = self.ask("engine", msg or self.say("Go on with this?"), self.app(), yes=self.say("Go on"), no=self.say("Stop"))
                if answer != "yes":
                    group_no.add(act.get("call"))
                    results.append(self.result(act, "The person said no.", error=True, no=True))
                    abort = "Not done: the person said no."
                    if answer == "said":
                        heard += self.hear()
                    continue
            if act in seen_acts:
                at = seen_acts.index(act)
                self.place_in = (at + 1, len(seen_acts), seen_acts[at + 1:])
            r = self.do(act)
            if act.get("checks"):
                r["acknowledged"] = act["checks"]
            results.append(r)
            if turn.hook:
                turn.hook("after", i)
            if r.get("spoke") and not self.stopping:
                new = self.hear()
                if self.waits:
                    new += self.pause()
                abort = "Not done: Hands was stopped." if self.stopping else hears(new)
                continue
            if r.get("took_over"):
                heard += self.pause()
                abort = "Not done: Hands was stopped." if self.stopping else \
                    "Not done: the person took over for a moment. Plan again from the new screenshot and parts."
                continue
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
        self.place_in = (1, 1, [])
        if taught and not self.stopping:
            new, how = self.wait_for_step()
            heard += new
            taught["text"] = ("The person said something instead of doing it; read it." if new else
                              "The person asked for the next step. Check the new screen before continuing." if how == "next" else
                              "The person pressed something; the new screenshot shows what it did. Show the next step, or say it is done.")
        return results, heard

    def pause(self) -> list:
        """The person has the computer until they say go on (or say anything else). -> what they said, if anything. When
        the touch was only the press that opened the Core, Hands goes on by itself once the Core lets go."""
        self.show.now("left")
        left = time.monotonic()
        for_core = self.core
        self.goes = self.waits = False
        self.set_state("paused", self.say("paused, you have it"))
        lines: list = []
        quiet = time.time()
        while not self.stopping:
            if self.locked():
                self.stop("locked")
                break
            lines = self.hear()
            if lines or self.goes:
                break
            if left and time.monotonic() - left > LEFT:
                self.show.rest()
                left = 0
            for t, what in self.read_touched():
                if what == "core":
                    for_core = for_core or bool(self.touch_at) and 0 <= t - self.touch_at <= FOR_CORE
                    quiet = time.time()
            if for_core and not self.core:
                break
            if time.time() - quiet > self.idle:
                self.stop("idle")
                break
            time.sleep(0.1)
        self.show.rest()
        self.goes = self.waits = False
        self.touch_at = 0
        self.fresh_start()
        self.done_since_look = True
        if not self.stopping:
            self.set_state("working", self.say("Going on"), phase="look")
        return lines

    def work(self, text: str) -> None:
        self.fresh_start()
        self.goes = self.waits = False
        self.tally = {"n": 0, "back": 0, "final": 0}
        self.log = []
        self.task, self.words, self.coming = "", "", ""
        self.worked_in = None
        self.wrong = False
        self.looked.clear()
        self.ask_anew(text.split("\n")[-1])
        self.set_state("working", self.say("Looking…"), phase="look")
        while not self.ready.wait(0.05):
            if self.stopping or self.locked():
                self.stop("locked")
                return
        able = self.renew() if self.unready else self.adapter is not None
        if self.stopping:
            return
        if not able:
            self.wrong = True
            self.speak(self.unready or self.say("Hands could not get ready. Say it again to try once more."))
            return
        self.begin(text)
        fine = True
        for _ in range(MAX_ROUNDS):
            self.set_state("working", "", phase="think")
            try:
                turn = self.model_turn()
            except (TookOver, Spoke) as e:
                new = self.hear() if isinstance(e, Spoke) else []
                if not self.stopping and (isinstance(e, TookOver) or self.waits):
                    new += self.pause()
                if self.stopping:
                    return
                if new:
                    self.ask_anew(new[-1])
                self.set_state("working", self.say("Looking…"), phase="look")
                self.begin("\n".join(new) or GIVEN_BACK)
                continue
            except Stopped:
                return
            if turn is None or self.stopping:
                self.show.rest()
                return
            if turn.notes:
                self.set_state("working", turn.notes[-1].split("\n")[0][:120], phase="act")
            if turn.text:
                self.speak(turn.text)
            if not turn.acts:
                self.show.rest()
                if self.tally["n"] and fine:
                    self.at = len(self.parts_asked)
                return
            results, heard = self.do_acts(turn)
            fine = not any(r.get("error") or r.get("no") for r in results)
            if heard and not self.stopping:
                self.ask_anew(heard[-1])
            if self.stopping:
                return
            self.show.rest()
            self.adapter.reply(results, self.look_now(), heard)
        self.speak(self.say("I stopped to check with you. Say go on and I carry on."))

    def prepare(self) -> None:
        """What the first answer needs: Takumi's words, its commands, the engine's key. Read while the person speaks, and
        again with the next instruction when something of it could not be had: Hands stays on meanwhile, and says so."""
        old, self.unready = self.adapter if self.make else None, ""
        try:
            if old is not None:
                self.adapter = None
                if hasattr(old, "close"):
                    old.close()
            self.say.read()
            self.load_manifest()
            if self.adapter is None and self.make:
                self.adapter = self.make(self.manifest_path)
                if self.adapter is None:
                    self.unready = self.say("Hands could not read its key.")
                    return
            if hasattr(self.adapter, "set_commands"):
                self.adapter.set_commands(self.manifest)
            with self.lock:                     # nothing is started any more once Hands is on its way out
                if hasattr(self.adapter, "ready") and not self.stopping:
                    self.adapter.ready()
        except Exception:
            traceback.print_exc()
            self.unready = self.say("Hands could not get ready. Say it again to try once more.")
        finally:
            self.ready.set()

    def falter(self) -> None:
        """Hands itself went wrong in the middle of something: nothing more of it is done, and the person is told."""
        if self.dropped is None and hasattr(self.adapter, "cancel"):
            with contextlib.suppress(Exception):
                self.adapter.cancel()
        with contextlib.suppress(Exception):
            self.show.rest()
        self.wrong = True
        self.rec.write(fault=type(sys.exc_info()[1]).__name__)
        self.speak(self.say("Something went wrong in Hands, so it stopped there. Look at what was done, then say it again."))

    def renew(self) -> bool:
        """Gets ready once more, in a thread, so that a stop is heard meanwhile. -> whether anything can be asked now"""
        if self.make:
            self.ready.clear()
            threading.Thread(target=self.prepare, daemon=True).start()
        while not self.ready.wait(0.05):
            if self.locked():
                self.stop("locked")
            if self.stopping:
                return False
        return not self.unready and self.adapter is not None

    def follow(self) -> None:
        """What is drawn over a window goes with it, whatever else Hands is doing."""
        while not self.stopping:
            time.sleep(0.4)
            if any(i.get("win") for i in list(self.items.values())):
                g = self.glance()
                if g is not None and not self.stopping:
                    self.show.follow(g.get("windows"))

    def claim(self) -> None:
        write_atomic(self.path("pid"), "%d\n" % os.getpid())
        self.claimed = open(self.path("pid"), encoding="ascii")     # held open: closing it lets the lock go
        try:
            fcntl.flock(self.claimed, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            pass
        for f in ("touched", "own"):            # the last session's: nothing in it is about this one
            try:
                os.truncate(self.path(f), 0)
            except OSError:
                pass

    def run(self) -> None:
        self.claim()
        self.show.end()
        self.set_state("listening", "")
        self.rec.write(start=self.engine_name, model=self.model)
        threading.Thread(target=self.follow, daemon=True).start()
        threading.Thread(target=self.prepare, daemon=True).start()
        try:
            while not self.stopping:
                if self.locked():
                    self.stop("locked")
                    break
                lines = self.hear(go_on=True)
                if not lines:
                    if time.time() - self.last_heard > self.idle:
                        self.stop("idle")
                        break
                    time.sleep(0.1)
                    continue
                try:
                    self.work("\n".join(lines))
                except Stopped:
                    pass
                except Exception:           # a fault of Hands' own ends what it was doing, never Hands
                    traceback.print_exc()
                    self.falter()
                self.last_heard = time.time()
                if not self.stopping:
                    self.set_state("listening", self.step if self.words else "")
        finally:
            self.stopping = True
            # Wayland proxies must be destroyed before their display. Python
            # can collect them in the opposite order at interpreter shutdown.
            try:
                self.hands.close()
            finally:
                try:
                    with self.lock:
                        if hasattr(self.adapter, "close"):
                            self.adapter.close()
                finally:
                    self.finish()


def adapter_for(info: dict, run: str, manifest: str):
    """Only API engines read an API key. Signed-in harnesses return plans for the same checked loop. manifest: the file
    Takumi's commands are in."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_MODEL")
    if fake:
        return models.Scripted(fake, run)
    engine, effort = info.get("engine", ""), info.get("effort") or "medium"
    standing = always()
    system = models.SYSTEM + ("\n\nWhat the person asks of you every time, in their own words:\n" + standing if standing else "")
    if engine in ("claude", "codex"):
        from harness import Harness
        return Harness(engine, info.get("binary") or engine, info.get("model") or "", effort, run, system=system)
    rc, key = bridge("key", engine, timeout=20)
    key = key.strip()
    if rc != 0 or not key:
        return None
    rc, out = bridge("tools", engine, manifest, timeout=60)
    try:
        tools = json.loads(out) if rc == 0 else []
    except ValueError:
        tools = []
    if engine == "openai":
        return models.OpenAI(key, info.get("model", ""), tools, system=system, endpoint=info.get("endpoint", ""), effort=effort)
    return models.Anthropic(key, info.get("model", ""), tools, system=system, effort=effort)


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
    engine = Engine(None, see, act, info.get("engine", "") or "fake", info.get("model", ""),
                    make=lambda manifest: adapter_for(info, run, manifest))

    def on_signal(signum, frame):
        engine.stop("asked")

    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, on_signal)
    engine.run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
