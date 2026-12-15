#!/usr/bin/env python3
"""Hands' engine (docs/hands.md, "How it works"), run in the background by `takumi hands start`.

It reads instructions from the inbox, sends the engine (lib/hands/models.py) the conversation, what was said and
what it now sees (lib/hands/see.py), and does the acts that come back: a Takumi command (through lib/hands.sh, the
assistant's own checks and risk), a named part, the pointer and keys (lib/hands/act.py), a drawing, a question, or
a step taught (a ring and why, then it waits for the person's own press).
It talks to the shell through $XDG_RUNTIME_DIR/takumi/hands/:

  pid          this process                state.json   {rev, on, mode, step, engine, since}
  draw.json    {rev, items}: what the overlay draws, in logical pixels of the output named
  inbox        instructions, one a line, "<typed|voice-held|voice-free>\t<words>" (takumi hands tell, the Core);
               "go on" ends a pause
  ask.json     a question that waits on the person: {id, kind, question, detail, countdown, yes, no, …}
  answer       the Core's "<id> yes" or "<id> no"
  touched      the Core: a line "<epoch ms> …" each time the person moved the pointer or pressed a key
  own          act.py: a line "<epoch ms> <kind>" for each act Hands injected

What it will not do without the person is enforced here, not only asked of the model: an act whose target reads
as sending, posting, paying, buying, deleting, submitting or publishing waits on ask.json (three seconds, then it
goes on, unless hands.toml says confirm = "always"); risk 1 and 2 commands ask; it never types into a password or
secret field; it stops when the screen locks; it pauses when the person touches the computer. Every act is a line
in the session's record (lib/hands/record.py), which Earlier reads. Screenshots stay in memory.
"""
from __future__ import annotations

import collections
import contextlib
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
COUNTDOWN = 3                # seconds before a held act goes on by itself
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
# How a line of the inbox came, as the model is told it.
HOW = {"typed": "typed", "voice-held": "said, holding the talk key", "voice-free": "heard while listening freely"}
GO_ON = {"go on", "go", "carry on", "continue", "go ahead", "resume", "keep going"}


class TookOver(Exception):
    """Raised from act.py's on_act, before anything is sent, when the person touched the computer mid-act."""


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

    # --- Files the shell reads ---

    def path(self, name: str) -> str:
        return os.path.join(self.dir, name)

    def set_state(self, mode: str | None = None, step: str | None = None, on: bool = True) -> None:
        with self.lock:
            if mode is not None:
                self.mode = mode
            if step is not None:
                self.step = step[:200]
            self.rev_state += 1
            write_atomic(self.path("state.json"), json.dumps(
                {"rev": self.rev_state, "on": on, "mode": self.mode, "step": self.step, "engine": self.engine_name,
                 "since": self.started}, ensure_ascii=False))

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

    def show_words(self, text: str) -> None:
        text = text.strip()
        if not text:
            return
        self.draw({"id": "w", "kind": "words", "output": self.output, "x": 0, "y": 0, "text": text[:400],
                   "color": conf_get("words", "ink"), "size": 18})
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
        out = []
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
                bits = "%s %s “%s” at %d,%d" % (p.get("id"), p.get("role", ""), p.get("name", ""), cx, cy)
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
        qid = "q%d" % self.qn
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

    def hold(self, act, name: str, where=None, question: str = "") -> dict | None:
        """An act that cannot be taken back waits on the person, with Hands' pointer on its target. None: go on."""
        if where is not None:
            with self.acting():
                self.hands.move(*where)
        countdown = 0 if conf_get("confirm", "countdown") == "always" else COUNTDOWN
        f = self.look.get("focused") or {}
        detail = " · ".join(x for x in (f.get("title", ""), self.app()) if x)
        answer = self.ask("irreversible", question or self.say("Press {name} in {app}?", name=name, app=self.app()), detail,
                          yes=self.say("{name} now", name=name), no=self.say("Stop"), countdown=countdown, undo="never")
        if answer in ("yes", "timeout"):
            return None
        if answer == "no":
            return self.result(act, "The person said no: it was not done. Do not try it again unless they ask.", no=True)
        return self.result(act, "Not done: Hands was stopped.", error=True)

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
        try:
            k = act.get("kind")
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
            return self.result(act, "Not done: the person took over in the middle of it. Look again before going on.",
                               error=True, took_over=True)
        except Exception as e:  # an act that breaks is told to the model, never the end of Hands
            if type(e).__name__ == "Unavailable":   # act.Unavailable: no pointer device here, no wtype
                if not self.unavailable_said:
                    self.unavailable_said = True
                    self.show_words(self.say("{why}. Hands carries on with the apps' named parts and keys.", why=str(e).rstrip(".")))
                return self.result(act, "%s. Use the named parts (part_press, part_fill, part_choose) and keys instead." % str(e).rstrip("."), error=True)
            traceback.print_exc()
            return self.result(act, "It did not work: %s" % e, error=True)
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
            end = time.time() + min(float(i.get("seconds", 1) or 1), 10)
            while time.time() < end and not self.stopping:
                time.sleep(0.05)
            return self.result(act, "OK")
        if n == "unsupported":
            return self.result(act, "Hands cannot do %s; use another action." % i.get("member", "that"), error=True)
        have_xy = i.get("x") is not None and i.get("y") is not None
        gx, gy = self.to_global(i["x"], i["y"]) if have_xy else self.hands.where()
        note = " Modifier keys were not held: Hands cannot hold them during a press." if i.get("mods") else ""
        if n == "click":
            target = self.part_at(gx, gy)
            name = str((target or {}).get("name", ""))
            if name and IRREVERSIBLE.search(name):
                held = self.hold(act, name, (gx, gy))
                if held:
                    return held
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
            low = combo.lower().replace(" ", "")
            focus = self.focused_part()
            f = self.look.get("focused") or {}
            window = "%s %s" % (f.get("app_id", ""), f.get("title", ""))
            if low in SEND_KEYS and (COMPOSE.search(window) or (focus and IRREVERSIBLE.search(str(focus.get("name", ""))))):
                held = self.hold(act, combo, question=self.say("Press {keys} in {app}? It sends.", keys=combo, app=app))
                if held:
                    return held
            elif low in ("return", "enter", "kp_enter", "space") and focus and IRREVERSIBLE.search(str(focus.get("name", ""))):
                held = self.hold(act, str(focus.get("name")))
                if held:
                    return held
            self.working(self.say("Pressing {keys}", keys=combo))
            with self.acting():
                for _ in range(max(1, min(int(i.get("repeat", 1) or 1), 50))):
                    self.hands.keys(combo)
            self.rec.act("Hands pressed %s in %s" % (combo, app), "keys", app, combo)
            return self.result(act, "OK")
        if n == "type":
            text = str(i.get("text", ""))
            focus = self.focused_part()
            if self.secret_part(focus) or CARD_DIGITS.match(text.strip()) and sum(c.isdigit() for c in text) >= 13:
                return self.refuse_secret(act, str((focus or {}).get("name", "")))
            f = self.look.get("focused") or {}
            if text.endswith("\n") and COMPOSE.search("%s %s" % (f.get("app_id", ""), f.get("title", ""))):
                held = self.hold(act, self.say("Enter"), question=self.say("Type and send it in {app}?", app=app))
                if held:
                    return held
            where = str((focus or {}).get("name", ""))
            self.working(self.say("Typing in {app}", app=app))
            with self.acting():
                self.hands.type_text(text)
            short = text if len(text) <= 60 else text[:59] + "…"
            self.rec.act("Hands typed “%s”%s in %s" % (short.replace("\n", " "), " into " + where if where else "", app), "type", app, where)
            return self.result(act, "OK")
        return self.result(act, "Hands cannot do %s." % n, error=True)

    def do_part(self, act: dict) -> dict:
        how = act["name"]
        pid = str(act["input"].get("part", ""))
        text = act["input"].get("text")
        p = self.part(pid)
        if not p:
            return self.result(act, "There is no part %s on the screen now; look again." % pid, error=True)
        name = str(p.get("name", "")) or pid
        app = self.app()
        center = (int((p.get("x", 0) or 0) + (p.get("w", 0) or 0) / 2), int((p.get("y", 0) or 0) + (p.get("h", 0) or 0) / 2))
        if how == "fill":
            if self.secret_part(p) or (text and CARD_DIGITS.match(str(text).strip()) and sum(c.isdigit() for c in str(text)) >= 13):
                return self.refuse_secret(act, name)
        elif how in ("press", "choose"):
            reads = name if how == "press" else "%s %s" % (name, text or "")
            if IRREVERSIBLE.search(reads):
                held = self.hold(act, name if how == "press" else str(text or name), center)
                if held:
                    return held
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
        p = self.part(str(i.get("part", ""))) if i.get("part") else None
        if p:
            gx, gy = (p.get("x", 0) or 0) + (p.get("w", 0) or 0) / 2.0, (p.get("y", 0) or 0) + (p.get("h", 0) or 0) / 2.0
            x, y = int(round(gx - self.origin[0])), int(round(gy - self.origin[1]))
            r = int(max(p.get("w", 0) or 0, p.get("h", 0) or 0) / 2 + 10)
        elif i.get("x") is not None and i.get("y") is not None:
            x, y = self.to_local(i["x"], i["y"])
            r = 28
        else:
            return self.result(act, "Say where to press: a part's id, or x and y.", error=True)
        self.draw({"id": "t", "kind": "ring", "x": x, "y": y, "r": max(16, r)})
        if why:
            self.show_words(why)
        return self.result(act, "Shown; the person has not pressed it yet.", teach=True)

    def wait_for_press(self) -> list:
        """After a step shown: until the person presses something (a touched line not Hands' own, once the touches
        have been quiet for a moment) or says something. What they said, if anything."""
        self.set_state("waiting", self.step)
        self.since_ms = now_ms()
        self.pending_touch = []
        pressed = 0.0
        while not self.stopping:
            if self.locked():
                self.stop("locked")
                break
            got = self.read_inbox()
            if got:
                said = self.heard(got)
                if said:
                    return said
            for l in self.read_lines("touched"):
                t, kind = self._ms(l), (l.split() + ["", ""])[1]
                if t is not None and t > self.since_ms and kind not in ("move", "motion"):
                    pressed = time.time()
            if pressed and time.time() - pressed > 0.8:
                break
            if not pressed and time.time() - self.last_heard > self.idle:
                self.stop("idle")
                break
            time.sleep(0.1)
        with self.lock:
            self.items.pop("t", None)
            self.write_draw()
        self.since_ms = now_ms()
        self.set_state("working", self.say("Looking…"))
        return []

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

    def do_takumi(self, act: dict) -> dict:
        rc, out = bridge("check", act["name"], self.manifest_path, stdin=json.dumps(act.get("input") or {}))
        try:
            call = json.loads(out)
        except ValueError:
            return self.result(act, "There is no tool called %s." % act["name"], error=True)
        if call.get("why"):
            return self.result(act, call["why"], error=True)
        line, risk = call.get("line", ""), int(call.get("risk", 0))
        if risk >= 1:
            undo = call.get("undo", "")
            answer = self.ask("risk", self.say("Run {line}?", line=line), call.get("summary", ""),
                              yes=self.say("Run"), no=self.say("Skip"), countdown=0, risk=risk,
                              undo="never" if undo == "never" else ("yes" if undo else ""), sudo=bool(call.get("sudo")))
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
                     undo=res.get("undo", ""), undo_argv=res.get("undo_argv") or [])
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
            if self.stopping:
                return None
            if self.locked():
                self.stop("locked")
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
        return "Claude" if self.engine_name == "anthropic" else "OpenAI"

    def trouble(self, turn) -> None:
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
        results, said, asked, abort, taught = [], [], False, "", []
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
            if not abort:
                # A new instruction while an act ran is read before the next one.
                new = self.heard(self.read_inbox())
                if new:
                    said += new
                    abort = "Not done: the person said something new first. Read it, and look again."
            if not abort and self.touched():
                resumed = self.pause()
                said += resumed
                abort = "Not done: Hands was stopped." if self.stopping else \
                    "Not done: the person took over for a moment. Look again before going on."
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
                    "Not done: the person took over for a moment. Look again before going on."
                continue
            if r.get("asked"):
                asked = True
            if r.get("teach"):
                taught.append(r)
            if r.get("no"):
                abort = "Not done: the person said no to an earlier step."
            elif r.get("error") and act.get("kind") == "computer":
                abort = "Not executed: an earlier computer action in this turn failed."
        if taught and not said and not self.stopping:
            said = self.wait_for_press()
            for r in taught:
                r["text"] = ("The person said something instead of pressing; read it." if said else
                             "The person pressed something. Look at the screen now: show the next step, or say it is done.")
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
            self.finish()


def adapter_for(info: dict, run: str):
    """The engine to talk to: the scripted one under test, else Anthropic's or OpenAI's with the assistant's key."""
    fake = os.environ.get("TAKUMI_HANDS_FAKE_MODEL")
    if fake:
        return models.Scripted(fake, run)
    engine = info.get("engine", "")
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
