#!/usr/bin/env python3
"""takumi agent connect: Takumi's one line in the hooks of an agent's own settings, and out again (docs/workshop.md).
  connect.py state <agent>          on, off, or why it cannot be read
  connect.py on|off <agent>         puts it in, or takes it out; everything else in the file stays as it is
  connect.py line <agent>           "free" when it has a status line to give and yours says none, else nothing
Taken out with nothing else changed since, the file is byte for byte what it was before."""
import json, os, re, sys
from pathlib import Path

HOME = Path(os.environ["HOME"])
KEPT = Path(os.environ.get("TAKUMI_AGENT_STATE") or HOME / ".local/state/takumi/agents") / "connect"
WHERE = {"claude": Path(os.environ.get("CLAUDE_CONFIG_DIR") or HOME / ".claude") / "settings.json",
         "codex": Path(os.environ.get("CODEX_HOME") or HOME / ".codex") / "hooks.json",
         "gemini": HOME / ".gemini/settings.json"}
SHELL_AND_FILES = "Bash|Write|Edit|MultiEdit|NotebookEdit|TodoWrite|TaskCreate|TaskUpdate"
# Each tool's own names for what happens (docs/workshop.md links each one's page).
EVENTS = {
    "claude": [("SessionStart", None), ("UserPromptSubmit", None), ("PreToolUse", "Bash"), ("PostToolUse", SHELL_AND_FILES), ("PostToolUseFailure", "Bash"),
               ("PermissionRequest", None), ("Notification", "permission_prompt|elicitation_dialog|elicitation_url_dialog|agent_needs_input"), ("Stop", None)],
    "codex": [("SessionStart", None), ("UserPromptSubmit", None), ("PreToolUse", "Bash"), ("PostToolUse", "Bash|apply_patch"), ("PermissionRequest", None), ("Stop", None)],
    "gemini": [("SessionStart", None), ("BeforeAgent", None), ("BeforeTool", "run_shell_command"), ("AfterTool", "run_shell_command|write_file|replace"), ("Notification", None), ("AfterAgent", None)]}

# The status line is the only place Claude Code says what is left of its limits (https://code.claude.com/docs/en/statusline):
# Takumi gives it one, never in place of yours.
STATUS = {"type": "command", "command": "takumi agent statusline"}
def ours_status(settings): return isinstance(settings.get("statusLine"), dict) and settings["statusLine"].get("command") == STATUS["command"]
def status_free(folder):
    """Nothing you wrote sets a status line: your own settings, and those of the project the agent is opened in."""
    for path in (WHERE["claude"], Path(folder) / ".claude/settings.json", Path(folder) / ".claude/settings.local.json"):
        try:
            if "statusLine" in load(path)[1]: return False
        except (ValueError, OSError): return False
    return True
def opened(agent, folder):
    """What takumi agent run hands the agent for this session alone."""
    return {"hooks": {e: [g] for e, g in groups(agent).items()}, **({"statusLine": dict(STATUS)} if agent == "claude" and status_free(folder) else {})}

def line(agent): return f"takumi agent hook {agent}"
def groups(agent):
    hook = {"type": "command", "command": line(agent), **({} if agent == "gemini" else {"async": True})}
    return {event: {**({"matcher": m} if m else {}), "hooks": [dict(hook)]} for event, m in EVENTS[agent]}
def ours(agent, group): return isinstance(group, dict) and any(isinstance(h, dict) and h.get("command") == line(agent) for h in group.get("hooks") or [])
def without(agent, settings):
    if agent == "claude" and ours_status(settings): settings = {k: v for k, v in settings.items() if k != "statusLine"}
    hooks = settings.get("hooks")
    if not isinstance(hooks, dict): return settings
    left = {}
    for event, list_ in hooks.items():
        if not isinstance(list_, list): left[event] = list_; continue
        keep = []
        for g in list_:
            if ours(agent, g):
                others = [h for h in g["hooks"] if not (isinstance(h, dict) and h.get("command") == line(agent))]
                if others: keep.append({**g, "hooks": others})
            else: keep.append(g)
        if keep or not list_: left[event] = keep
    out = {k: v for k, v in settings.items() if k != "hooks" or left}
    if left: out["hooks"] = left
    return out

def load(path):
    try: raw = path.read_text(encoding="utf-8")
    except FileNotFoundError: return None, {}
    settings = json.loads(raw) if raw.strip() else {}
    if not isinstance(settings, dict) or not isinstance(settings.get("hooks", {}), dict): raise ValueError
    return raw, settings
def save(path, raw):
    path = Path(os.path.realpath(path)); path.parent.mkdir(parents=True, exist_ok=True)      # a link to your dotfiles stays one
    mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
    new = path.with_name(path.name + ".takumi-new")
    fd = os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, mode)
    with os.fdopen(fd, "w", encoding="utf-8") as f: f.write(raw)
    os.chmod(new, mode); os.replace(new, path)
def text(settings, like):
    m = re.search(r"\n([ \t]+)\"", like or "")
    return json.dumps(settings, ensure_ascii=False, indent=(m[1] if m else 2)) + "\n"

def main():
    what, agent = sys.argv[1], sys.argv[2]
    path, before = WHERE[agent], KEPT / f"{agent}.before"
    try: raw, settings = load(path)
    except (ValueError, OSError):
        print(path); return 4
    on = all(any(ours(agent, g) for g in settings.get("hooks", {}).get(e) or []) for e, _ in EVENTS[agent])
    if what == "state": print("on" if on else "off"); return 0
    free = agent == "claude" and "statusLine" not in settings
    if what == "line":
        if free: print("free")
        return 0
    clean = without(agent, settings)
    if what == "on":
        if on and not free: return 5
        KEPT.mkdir(parents=True, exist_ok=True, mode=0o700)
        # What was there, to give back as it stood: its settings may hold a key, so it is yours alone.
        # Connected already and only the status line to add: what is kept from before is still the way back.
        if not (on and before.exists()):
            fd = os.open(before, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "w", encoding="utf-8") as f: json.dump({"was": raw}, f)
        hooks = {k: list(v) if isinstance(v, list) else v for k, v in clean.get("hooks", {}).items()}
        for event, g in groups(agent).items(): hooks[event] = (hooks.get(event) or []) + [g]
        save(path, text({**clean, "hooks": hooks, **({"statusLine": dict(STATUS)} if agent == "claude" and "statusLine" not in clean else {})}, raw)); return 0
    if clean == settings: return 5
    was = json.loads(before.read_text(encoding="utf-8")).get("was") if before.exists() else False
    try: same = was is not False and (json.loads(was) if was and was.strip() else {}) == clean
    except ValueError: same = False
    if same and was is None: os.unlink(path)
    elif same: save(path, was)
    else: save(path, text(clean, raw))
    if before.exists(): before.unlink()
    try: KEPT.rmdir()
    except OSError: pass
    return 0
if __name__ == "__main__": sys.exit(main())
