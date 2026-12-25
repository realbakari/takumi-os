#!/usr/bin/env python3
"""takumi agent hook: what a coding agent's own hook sends, on stdin, into that agent's live record (docs/workshop.md).
Prints the session's name and the state it is in now (working, waiting, idle, tool, or -), for takumi agent report.
Nothing it is sent leaves this computer. Whatever goes wrong, the agent goes on: the caller always exits 0."""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import AGENTS, NAMES, agent_above, note, now, plain, read, write
from changes import files, result
from outside import baseline

SHELL = ("Bash", "bash", "shell", "run_shell_command", "exec_command")
WRITES = ("Write", "Edit", "MultiEdit", "NotebookEdit", "apply_patch", "write", "edit", "write_file", "replace")
PLANS = ("TodoWrite", "TaskCreate", "TaskUpdate")
SAME = {"BeforeAgent": "UserPromptSubmit", "AfterAgent": "Stop", "BeforeTool": "PreToolUse", "AfterTool": "PostToolUse"}   # Gemini CLI's names

def session(agent, sent):
    """The session this belongs to. One Takumi started says its name; for one you started yourself, it is the agent's own
    process, and its record begins with the first thing it sends."""
    own = os.environ.get("TAKUMI_AGENT_SESSION", "")
    if own and (AGENTS / f"{own}.json").exists(): return own
    found = agent_above(os.getppid(), agent)
    if not found: return None
    pid, start = found
    name = f"{agent}-p{pid}"
    was = read(AGENTS / f"{name}.json")
    if was and was.get("start") == start: return name
    for old in (AGENTS / f"{name}.events", AGENTS / f"{name}.changed"):      # another process had this number
        try: old.unlink()
        except OSError: pass
    # Stopped by hand before it said anything: takumi agent stop gave it a ring of its own (lib/agents.sh).
    try: (AGENTS / f"found-{pid}.json").unlink()
    except OSError: pass
    write(AGENTS / f"{name}.json", {"session": name, "agent": agent, "name": NAMES[agent], "pid": pid, "start": start,
          "dir": str(sent.get("cwd") or os.getcwd()), "since": int(now()), "state": "idle", "changed": int(now()), "window": None, "byhand": True})
    return name

def take(agent, sent):
    kind = str(sent.get("hook_event_name") or "")
    kind = SAME.get(kind, kind)
    name = session(agent, sent)
    if not name: return "", "-"
    baseline(name)                                   # its first word: your settings as they are before it does anything
    t = round(now(), 2)
    tool, given = str(sent.get("tool_name") or ""), sent.get("tool_input")
    given = given if isinstance(given, dict) else {}
    ident = str(sent.get("tool_use_id") or "")
    base = {"t": t, **({"id": ident} if ident else {}), **({"by": plain(sent["agent_type"], 40)} if sent.get("agent_type") else {})}
    if kind == "UserPromptSubmit":
        note(name, {**base, "k": "turn", "goal": plain(sent.get("prompt"), 240)}); return name, "working"
    if kind in ("Stop", "Interrupt"):
        note(name, {**base, "k": "idle", **({"stopped": True} if kind == "Interrupt" else {})}); return name, "idle"
    if kind == "SessionEnd":
        note(name, {**base, "k": "end"}); return name, "idle"
    if kind == "SessionStart": return name, "-"
    if kind == "PermissionRequest" or kind == "Notification" and str(sent.get("notification_type")) in ("permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input", "ToolPermission"):
        what = plain(given.get("command") or given.get("file_path") or given.get("description") or sent.get("message") or tool, 2000)
        note(name, {**base, "k": "ask", "what": what, **({"tool": tool} if tool else {})}); return name, "waiting"
    if kind == "PreToolUse" and tool in SHELL:
        note(name, {**base, "k": "run", "what": plain(given.get("command"), 200), "state": "now"}); return name, "-"
    if kind in ("PostToolUse", "PostToolUseFailure"):
        answer = sent.get("tool_response")
        failed = kind == "PostToolUseFailure" or isinstance(answer, dict) and bool(answer.get("error"))
        if tool in SHELL:
            said = sent.get("error") if kind == "PostToolUseFailure" else answer
            if isinstance(said, dict): said = "\n".join(str(said.get(k) or "") for k in ("stdout", "stderr", "output", "llmContent", "error"))
            # A failed answer without a hook of its own says so in its first line ("Exit code 1").
            failed = failed or str(said or "").lstrip().startswith("Exit code ")
            note(name, {**base, "k": "run", "what": plain(given.get("command"), 200), **result(said, failed)})
            return name, "tool"
        if tool in WRITES and not failed:
            note(name, *({**base, **e} for e in files(tool, given, answer, str(sent.get("cwd") or "")))); return name, "tool"
        if tool in PLANS: return name, "tool"
    return name, "-"

if __name__ == "__main__":
    agent = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        sent = json.loads(sys.stdin.read(16_000_000))
        name, state = take(agent, sent) if agent in NAMES and isinstance(sent, dict) else ("", "-")
    except (ValueError, OSError): name, state = "", "-"
    print(name or "-", state)
