"""What Hands keeps (docs/hands.md, "Kept"): one file a session in ~/.local/state/takumi/hands/, the last thirty.

Each line is one JSON object with its time ("t", epoch seconds):
  {"start": engine, "model"}             the session began
  {"said": words}                        what the person said or typed to Hands
  {"words": words}                       what Hands said back
  {"act": "Hands pressed Send in Mail", "kind", "app", "target"}   an act on the computer, as Earlier shows it
  {"act": "Hands ran takumi theme set ember", "kind": "command", "ran", "status", "undo", "undo_argv"}
  {"asked": question, "why", "answer": yes|no|timeout|stopped}       a question Hands waited on
  {"refused": "takumi power off", "why": "session"}                  an act refused with no question asked
  {"end": why}                           the session ended
Never a picture, never a key, never what was typed into a secret field (Hands refuses to type those).
lib/earlier.sh reads the act lines as moments of the day, with Undo for a command that can be put back.
"""
from __future__ import annotations

import json
import os
import time

KEEP = 30


def state_dir() -> str:
    return os.path.join(os.path.expanduser("~"), ".local", "state", "takumi", "hands")


class Record:
    def __init__(self, folder: str | None = None, keep: int = KEEP):
        self.folder = folder or state_dir()
        os.makedirs(self.folder, mode=0o700, exist_ok=True)
        stamp = time.strftime("%Y%m%d-%H%M%S", time.localtime())
        self.path = os.path.join(self.folder, "%s-%d.jsonl" % (stamp, os.getpid()))
        fd = os.open(self.path, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600)
        os.close(fd)
        self.prune(keep)

    def prune(self, keep: int) -> None:
        files = sorted(f for f in os.listdir(self.folder) if f.endswith(".jsonl"))
        for f in files[:-keep] if len(files) > keep else []:
            try:
                os.remove(os.path.join(self.folder, f))
            except OSError:
                pass

    def write(self, **line) -> float:
        """One line, with its time, which names it from then on (takumi hands undo <time>): never a whole second, which
        programs write in more than one way."""
        t = round(time.time(), 3)
        t = round(t + 0.001, 3) if t == int(t) else t
        line = {"t": t, **line}
        try:
            with open(self.path, "a", encoding="utf-8") as f:
                f.write(json.dumps(line, ensure_ascii=False) + "\n")
        except OSError:
            pass
        return t

    def act(self, words: str, kind: str, app: str = "", target: str = "", **more) -> float:
        return self.write(act=words, kind=kind, app=app, target=target, **more)
