"""What Workshop's parts share (docs/workshop.md): where the live record is, how an event is written and read, and what
is never written down. An agent's record is a file of its own, a line of JSON an event, in the session's runtime folder:
in memory, yours alone, and gone when you sign out."""
import fcntl, json, os, re, subprocess, time
from pathlib import Path

HOME = Path(os.environ.get("HOME", "/"))
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or HOME / ".cache") / "takumi"
AGENTS = RUN / "agents"
PROC = Path(os.environ.get("TAKUMI_PROC", "/proc"))
NAMES = {"claude": "Claude Code", "codex": "Codex", "opencode": "OpenCode", "gemini": "Gemini CLI"}
MOST = 1_000_000          # bytes of one agent's record: past it the older half goes
LINES, WIDE = 14, 160     # of a change kept to be shown

# Files whose insides are never kept: their names are, so you see they were touched.
SECRET = re.compile(r"(^|/)(\.env(\..*)?|\.netrc|\.pypirc|\.npmrc|credentials[^/]*|secrets?(\.[^/]*)?|id_(rsa|ed25519|ecdsa|dsa)[^/]*|[^/]*\.(pem|key|p12|pfx|kdbx|age|gpg))$", re.I)
# In a command or a line of code: what follows a word for a secret, a bearer token, a sign-in in an address.
HIDE = [(re.compile(r"((?:api[_-]?key|token|secret|passw(?:or)?d|passphrase|credential)[\w-]*[\"']?\s*[:=]\s*[\"']?)([^\s\"',;)]{4,})", re.I), r"\1…"),
        (re.compile(r"(--?(?:token|password|secret|api-key)[= ])(\S+)", re.I), r"\1…"),
        (re.compile(r"(Bearer\s+)[\w.~+/=-]{8,}", re.I), r"\1…"),
        (re.compile(r"(\w+://[^\s/:@]+:)[^\s/@]+@"), r"\1…@"),
        (re.compile(r"\b(?:sk|pk|rk|ghp|gho|ghs|github_pat|glpat|xox[abps])[-_][\w-]{12,}"), "…"),
        (re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "…")]

def now(): return float(os.environ.get("TAKUMI_NOW") or time.time())
def plain(text, most=200):
    """One line, no control characters, nothing secret, no longer than `most`."""
    text = re.sub(r"[\x00-\x1f\x7f]+", " ", str(text or "")).strip()
    for rx, to in HIDE: text = rx.sub(to, text)
    return text if len(text) <= most else text[:most - 1] + "…"
def code(text):
    """A line of a change as it stands, its indent kept."""
    text = re.sub(r"[\x00-\x08\x0a-\x1f\x7f]", "", str(text)).replace("\t", "    ")
    for rx, to in HIDE: text = rx.sub(to, text)
    return text if len(text) <= WIDE else text[:WIDE - 1] + "…"

def read(path):
    try: return json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError, RecursionError): return None
def write(path, what):
    """Whole or not at all, and yours alone."""
    path = Path(path); path.parent.mkdir(parents=True, exist_ok=True)
    new = path.with_name(f"{path.name}.{os.getpid()}.new")
    fd = os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f: f.write(json.dumps(what, ensure_ascii=False, separators=(",", ":")) + "\n")
    os.replace(new, path)

def record(session): return AGENTS / f"{session}.events"
def note(session, *events):
    """Events at the end of an agent's record. The kernel holds the lock, and lets go when its holder ends."""
    if not events: return
    AGENTS.mkdir(parents=True, exist_ok=True)
    path = record(session)
    fd = os.open(path, os.O_RDWR | os.O_CREAT | os.O_APPEND, 0o600)
    with os.fdopen(fd, "r+", encoding="utf-8") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        if os.fstat(f.fileno()).st_size > MOST:
            f.seek(0); kept = f.readlines(); kept = kept[len(kept) // 2:]
            f.seek(0); f.truncate(); f.writelines(kept)
        for e in events: f.write(json.dumps(e, ensure_ascii=False, separators=(",", ":")) + "\n")
def events(session):
    try: lines = record(session).read_text(encoding="utf-8").splitlines()
    except OSError: return []
    out = []
    for line in lines:
        try: out.append(json.loads(line))
        except ValueError: pass
    return out

# --- Processes: Linux's /proc; ps where there is none (a Mac, for the tests) ---
def stat(pid):
    """(name, parent, when it started in ticks) of a process, or None."""
    try:
        raw = (PROC / str(pid) / "stat").read_text(encoding="utf-8", errors="replace")
        name, rest = raw[raw.index("(") + 1:raw.rindex(")")], raw[raw.rindex(")") + 2:].split()
        return name, int(rest[1]), int(rest[19])
    except (OSError, ValueError, IndexError): pass
    if (PROC / "self").exists(): return None
    got = subprocess.run(["ps", "-o", "ppid=,comm=", "-p", str(pid)], capture_output=True, text=True).stdout.split(None, 1)
    return (os.path.basename(got[1].strip()), int(got[0]), 0) if len(got) == 2 else None
def args(pid):
    try: return [a.decode("utf-8", "replace") for a in (PROC / str(pid) / "cmdline").read_bytes().split(b"\0") if a]
    except OSError: return []
def named(pid, name):
    """The agent this process is, by its program's name or its script's under node, bun or deno; or None."""
    base = os.path.basename(name)
    if base in NAMES: return base
    argv = args(pid)
    script = argv[1] if len(argv) > 1 and os.path.basename(argv[0]) in ("node", "nodejs", "bun", "deno") else ""
    for prefix, agent in (("@openai/codex", "codex"), ("@anthropic-ai/claude-code", "claude"),
                          ("@google/gemini-cli", "gemini"), ("opencode-ai", "opencode")):
        if f"/{prefix}/" in script and os.path.basename(script) in ("cli.js", "index.js", "codex.js", "opencode"):
            return agent
    for a in argv[:1] + [script]:
        a = re.sub(r"\.(c|m)?js$", "", os.path.basename(a))
        if a in NAMES: return a
    return None
def agent_above(pid, agent):
    """(pid, start) of the agent a hook was run by: the nearest one of that name among its parents."""
    for _ in range(16):
        s = stat(pid)
        if not s or pid <= 1: return None
        if named(pid, s[0]) == agent: return pid, s[2]
        pid = s[1]
    return None
