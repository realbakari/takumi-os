#!/usr/bin/env python3
"""takumi agent limits: how much of a coding agent's own allowance is left (docs/workshop.md, "Limits"). Nobody is asked:
Claude Code hands its figures to takumi agent statusline, which keeps the last ones, and Codex writes them in the record
of each session. Only those figures are read there. A line of JSON an agent:
  {"agent", "at": when it said so, "windows": [{"minutes", "used": 0-100, "resets": epoch seconds or 0}]}"""
import heapq, json, math, os, stat, sys
from datetime import datetime
from pathlib import Path

HOME = Path(os.environ.get("HOME", "/"))
KEPT = Path(os.environ.get("TAKUMI_AGENT_STATE") or HOME / ".local/state/takumi/agents") / "limits"
CODEX = Path(os.environ.get("CODEX_HOME") or HOME / ".codex") / "sessions"
TAIL = 262_144            # bytes of a record's end that are read: the figures come with every answer

def number(v):
    if not isinstance(v, (int, float)) or isinstance(v, bool): return None
    try: return float(v) if math.isfinite(v) else None
    except OverflowError: return None
def window(minutes, used, resets):
    used, resets, minutes = number(used), number(resets), number(minutes)
    if used is None or not minutes or minutes < 1: return None
    return {"minutes": int(minutes), "used": max(0, min(100, round(used, 1))), "resets": int(resets or 0)}
def said(text):
    try: return datetime.fromisoformat(str(text).replace("Z", "+00:00")).timestamp()
    except (ValueError, OverflowError, OSError): return None

def claude():
    """As takumi agent statusline kept them (https://code.claude.com/docs/en/statusline)."""
    try:
        with (KEPT / "claude.json").open("rb") as f:
            raw = f.read(TAIL + 1)
        if len(raw) > TAIL: return None
        kept = json.loads(raw)
    except (OSError, ValueError, RecursionError): return None
    if not isinstance(kept, dict) or not isinstance(kept.get("windows"), list): return None
    got = [window(w.get("minutes"), w.get("used"), w.get("resets")) for w in kept["windows"] if isinstance(w, dict)]
    return kept.get("at"), [w for w in got if w]

def held(v):
    """The first "rate_limits" with something in it, wherever it stands in a line."""
    if isinstance(v, dict):
        r = v.get("rate_limits")
        if isinstance(r, dict) and any(isinstance(r.get(k), dict) for k in ("primary", "secondary")): return r
        v = v.values()
    elif not isinstance(v, list): return None
    return next((r for r in map(held, v) if r), None)

def records():
    # A session can disappear while another is being written. Skip just
    # that entry and never block the Workshop on a pipe.
    for directory, _, names in os.walk(CODEX):
        for name in names:
            if not name.startswith("rollout-") or not name.endswith(".jsonl"): continue
            path = Path(directory) / name
            try: info = path.lstat()
            except OSError: continue
            if stat.S_ISREG(info.st_mode): yield info.st_mtime, path

def codex():
    """From its newest records (https://github.com/openai/codex, codex-rs/protocol: RateLimitSnapshot)."""
    for wrote, f in heapq.nlargest(5, records()):
        try:
            with open(f, "rb") as g:
                size = g.seek(0, 2); g.seek(max(0, size - TAIL)); lines = g.read(TAIL).splitlines()
        except OSError: continue
        for raw in reversed(lines):
            if b'"rate_limits"' not in raw: continue
            try:
                line = json.loads(raw)
                if not isinstance(line, dict): continue
                r = held(line)
            except (ValueError, RecursionError): continue
            if not r: continue
            at = said(line.get("timestamp")) or wrote
            got = []
            for k in ("primary", "secondary"):
                w = r.get(k)
                if not isinstance(w, dict): continue
                ends = w.get("resets_at")
                if number(ends) is None and number(w.get("resets_in_seconds")) is not None: ends = at + w["resets_in_seconds"]
                got.append(window(w.get("window_minutes"), w.get("used_percent"), ends))
            got = [w for w in got if w]
            if got: return at, got
    return None

def main():
    want = sys.argv[1:] or ["claude", "codex"]
    for name, read in (("claude", claude), ("codex", codex)):
        got = read() if name in want else None
        if not got or not number(got[0]) or not got[1]: continue
        print(json.dumps({"agent": name, "at": int(got[0]), "windows": sorted(got[1], key=lambda w: w["minutes"])}, separators=(",", ":")))
if __name__ == "__main__": main()
