"""Exercise both CLI wire formats and the real Hands loop with no provider or desktop."""
import json
import os
from pathlib import Path
import sys
import tempfile
import threading
import time
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib/hands"))
import engine
from harness import final_text, plan


def check_transport_retry():
    retry = {"type": "error", "message": "Reconnecting... 2/5"}
    fallback = {"type": "item.completed", "item": {"type": "error", "message": "Falling back to HTTPS"}}
    reply = {"type": "item.completed", "item": {"type": "agent_message", "text": '{"text":"Done"}'}}
    done = {"type": "turn.completed"}

    def read(*events):
        return final_text("codex", "\n".join(map(json.dumps, events)).encode())

    assert read(retry, fallback, reply, done) == reply["item"]["text"]
    for events in ((reply, retry, done), (reply, fallback, done), (retry, reply),
                   (reply, {"type": "turn.failed"}, done), (done, reply),
                   ({"type": "item.completed", "item": {"type": "command_execution"}}, reply, done)):
        try:
            read(*events)
        except ValueError:
            continue
        raise AssertionError("accepted an incomplete or tool-using turn")


check_transport_retry()

CLI = r'''#!/usr/bin/env python3
import json, os, sys, time
from pathlib import Path
argv = sys.argv
def value(flag):
    return argv[argv.index(flag) + 1]

assert not any(k in os.environ for k in ("OPENAI_API_KEY", "ANTHROPIC_API_KEY", "CODEX_API_KEY"))
assert value("--effort") == "low" and "--model" not in argv
assert not any("private" in arg for arg in argv)
data = sys.stdin.read()
if "-p" in argv:
    assert value("--tools") == "" and "--strict-mcp-config" in argv
    assert "--no-session-persistence" in argv and "--safe-mode" in argv
    content = json.loads(data)["message"]["content"]
    data = content[0]["text"]
    if len(content) > 1:
        assert content[1]["source"]["data"] == "YWJj"
else:
    assert value("--sandbox") == "read-only" and "--ephemeral" in argv
    assert value("--web-search") == "disabled" and "--ignore-user-config" in argv
    assert {"hooks", "shell_tool", "apps", "plugins", "computer_use", "unified_exec"} <= set(argv)
    if "--image" in argv:
        path = Path(value("--image"))
        assert path.is_symlink() and path.read_bytes() == b"abc"
assert "private request" in data and "private view" in data and "theme_set" in data
mode = os.environ.get("RESPONSE", "")
if mode == "fail":
    sys.exit("private provider error")
if mode == "wait":
    Path(os.environ["HOME"], "ready").touch()
    time.sleep(30)
if mode == "bad":
    answer = '{"actions":[{"name":"shell","input":{}}]}'
elif "next view" in data:
    assert "private reply" in data and "What next" in data and "private command" in data
    assert "abc" not in data and "YWJj" not in data
    answer = '{"text":"Complete"}'
else:
    answer = '{"note":"Changing theme","actions":[{"name":"theme_set","input":{"args":["private command"]}}]}'
if "-p" in argv:
    print(json.dumps({"type":"result","is_error":False,"result":answer}))
else:
    print(json.dumps({"type":"item.completed","item":{"type":"agent_message","text":answer}}))
    if mode != "cut":
        print('{"type":"turn.completed"}')
'''


def wait_for(condition):
    for _ in range(300):
        if condition():
            return
        time.sleep(0.01)
    raise AssertionError("timed out")


def check_cli(name, folder):
    cli = folder / name
    cli.write_text(CLI)
    cli.chmod(0o700)
    run = folder / "run"
    run.mkdir(exist_ok=True)
    with patch.object(engine, "bridge", side_effect=AssertionError("key requested")):
        adapter = engine.adapter_for({"engine": name, "binary": str(cli), "effort": "low"}, str(run))
    adapter.set_commands({"theme_set": {"usage": "<name>"}})
    image = b"abc" if name == "claude" or hasattr(os, "memfd_create") else None
    seen = {"text": "private view", "png": image}
    adapter.begin("private request", seen)
    turn = adapter.turn()
    assert turn.stop == "ok" and turn.notes == ["Changing theme"]
    assert turn.acts == [{"kind": "takumi", "name": "theme_set", "id": "0", "input": {"args": ["private command"]}}]
    adapter.reply([dict(id="0", text="private reply", image=b"abc", error=False)],
                  dict(text="private view next view", png=None), ["What next"])
    assert adapter.turn().text == "Complete"
    for problem in (["bad", "fail", "cut"] if name == "codex" else ["bad", "fail"]):
        adapter.begin("private request", seen)
        with patch.dict(os.environ, RESPONSE=problem):
            turn = adapter.turn()
        assert turn.stop == "error" and not turn.acts and "private" not in turn.message
    assert not list(run.iterdir())
    root = engine.Engine(adapter, None, SimpleNamespace(Hands=lambda **kwargs: None), name, idle=5)
    root.locked = lambda: False
    for redirect in (True, False):
        adapter.begin("private request", seen)
        response = []
        thread = threading.Thread(target=lambda: response.append(root.model_turn()), daemon=True)
        with patch.dict(os.environ, RESPONSE="wait"):
            thread.start()
            ready = folder / "ready"
            wait_for(ready.exists)
            if redirect:
                Path(root.path("inbox")).write_text("typed\tdo this instead\n")
            else:
                root.stopping = True
            thread.join(3)
        assert response == [None] and adapter.child is None
        assert not list(run.iterdir())
        ready.unlink()
        if redirect:
            assert not root.stopping and root.read_inbox() == [("typed", "do this instead")] and not root.read_inbox()
            Path(root.path("inbox")).unlink()
            adapter.begin("private request", seen)
            assert adapter.turn().acts[0]["name"] == "theme_set"


def check_engine():
    root = engine.Engine(None, None, SimpleNamespace(Hands=lambda **kwargs: None), "claude", idle=5)
    root.locked = lambda: False
    folder = Path(root.dir)
    bold = dict(id="p2", name="Bold", x=859, y=534, w=202, h=34, local_only=True)
    root.look = {"parts": [bold]}
    teach = plan('{"actions":[{"name":"teach","input":{"part":"p2","why":"Select Bold"}}]}', {}).acts[0]
    assert root.part_at(960, 551) is None and root.do_teach(teach)["error"] and "t" not in root.items
    del bold["local_only"]
    assert root.do_teach(teach)["teach"]
    assert [root.items["t"][key] for key in ("x", "y", "rx", "ry")] == [960, 551, 109, 25]
    state = lambda: json.loads((folder / "state.json").read_text())
    for words in ("go on", "explain that"):
        turn = plan('{"actions":[{"name":"teach","input":{"why":"Bold","x":12,"y":33}}]}', {})
        results = []
        thread = threading.Thread(target=lambda: results.append(root.do_acts(turn)), daemon=True)
        thread.start()
        wait_for(lambda: (folder / "state.json").exists() and state()["teaching"])
        assert state()["session"] == str(os.getpid()) and state()["engine"] == "claude"
        if words == "go on":
            # A delayed idle wake from the Core cannot distinguish a click
            # from moving the mouse. It must never confirm a teaching step.
            time.sleep(0.02)
            with (folder / "touched").open("a") as events:
                for suffix in ("", " move", " motion", " unknown"):
                    events.write(f"{engine.now_ms()}{suffix}\n")
            thread.join(1.3)
            assert thread.is_alive() and state()["teaching"], "idle activity advanced the guide"
        with (folder / "inbox").open("a") as inbox:
            inbox.write("typed\t" + words + "\n")
        thread.join(3)
        result, said, asked = results.pop()
        assert "pressed something" not in result[0]["text"] and not asked
        assert ("next step" in result[0]["text"]) == (words == "go on")
        assert bool(said) == (words != "go on")
        assert not state()["teaching"] and "t" not in root.items and not root.read_inbox()
    (folder / "answer").write_text("q1 yes\n")
    thread = threading.Thread(target=lambda: results.append(root.ask("irreversible", "Send?")), daemon=True)
    thread.start()
    wait_for(lambda: state()["mode"] == "waiting")
    q = json.loads((folder / "ask.json").read_text())
    assert q["id"] != "q1" and not state()["teaching"]
    (folder / "answer").write_text(q["id"] + " no\n")
    thread.join(3)
    assert results == ["no"]


def check_plans():
    valid = {"name": "part_press", "input": {"part": "p1"}}
    for bad in ({"name": "shell", "input": {"cmd": "pwd"}},
                {"name": "theme_set", "input": {"args": [12]}},
                {"name": "click", "input": {"x": 4}},
                {"name": "click", "input": {"x": 4, "y": True}},
                {"name": "keys", "input": {"combo": "space Return"}},
                {"name": "type", "input": {"text": "\ud800"}},
                {"name": "teach", "input": {"why": "??"}},
                dict(valid, approved=True)):
        try:
            plan(json.dumps({"actions": [valid, bad]}), {"theme_set": ""})
        except ValueError:
            continue
        raise AssertionError(bad)
    actions = [valid, {"name": "click", "input": {"x": 5, "y": 6}}, {"name": "draw_clear", "input": {}}]
    assert [a["kind"] for a in plan(json.dumps({"actions": actions}), {}).acts] == ["part", "computer", "draw"]
    assert plan('```json\n{"text":"Done"}\n```', {}).text == "Done"


with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, HOME=tmp, XDG_RUNTIME_DIR=tmp,
                                                     OPENAI_API_KEY="test", ANTHROPIC_API_KEY="test",
                                                     CODEX_API_KEY="test", TAKUMI_HANDS_FAKE_MODEL=""):
    check_plans()
    check_cli("claude", Path(tmp))
    check_cli("codex", Path(tmp))
    check_engine()
print("   Hands harnesses, plan validation, cancellation, teaching and session checks passed")
