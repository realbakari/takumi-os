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
from harness import Early, final_text, plan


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
argv, home = sys.argv, Path(os.environ["HOME"])
def value(flag):
    return argv[argv.index(flag) + 1]
def mode():
    try:
        return (home / "mode").read_text()
    except OSError:
        return ""
def send(**event):
    print(json.dumps(event), flush=True)
def answer(data):
    how = mode()
    if how == "fail":
        sys.exit("private provider error")
    if how == "wait":
        (home / "ready").touch()
        time.sleep(30)
    if how == "bad":
        return '{"actions":[{"name":"shell","input":{}}]}'
    if "next view" in data:
        assert "private reply" in data and "What next" in data
        return '{"text":"Complete"}'
    assert "private request" in data and "private view" in data
    return '{"note":"Changing theme","actions":[{"name":"name_task","input":{"name":"New theme"}},{"name":"theme_set","input":{"args":["private command"]}}],"text":""}'

with (home / "started").open("a") as f:
    f.write("%d %s\n" % (os.getpid(), os.getcwd()))
assert not any(k in os.environ for k in ("OPENAI_API_KEY", "ANTHROPIC_API_KEY", "CODEX_API_KEY"))
assert value("--effort") == "low" and "--model" not in argv
assert not any("private" in arg or "theme_set" in arg for arg in argv)
if "-p" in argv:
    assert value("--tools") == "" and "--strict-mcp-config" in argv and value("--max-turns") == "1"
    assert "--no-session-persistence" in argv and "--safe-mode" in argv
    guide = Path(value("--system-prompt-file")).read_text()
    assert guide.startswith("You are Hands") and "theme_set" in guide and "part_press" in guide and "private" not in guide
    seen = ""
    for line in sys.stdin:
        content = json.loads(line)["message"]["content"]
        text = content[0]["text"]
        if len(content) > 1:
            assert content[1]["source"] == {"type": "base64", "media_type": "image/jpeg", "data": "/9j/YWJj"}
        with (home / "messages").open("a") as f:
            f.write(json.dumps({"pid": os.getpid(), "text": text}) + "\n")
        seen += text
        reply = answer(text if "next view" not in text else seen)
        send(type="system", subtype="init")
        for i in range(0, len(reply), 9):
            send(type="stream_event", event={"type": "content_block_delta", "delta": {"type": "text_delta", "text": reply[i:i + 9]}})
        send(type="assistant", message={"content": [{"type": "text", "text": reply}]})
        if mode() == "limit":
            send(type="result", subtype="success", is_error=True, result="You have hit your limit\n{resets 3pm}")
        else:
            send(type="result", subtype="success", is_error=False, result=reply)
else:
    data = sys.stdin.read()
    assert data.startswith("You are Hands") and "theme_set" in data and "part_press" in data
    assert value("--sandbox") == "read-only" and "--ephemeral" in argv
    assert value("--web-search") == "disabled" and "--ignore-user-config" in argv
    assert {"hooks", "shell_tool", "apps", "plugins", "computer_use", "unified_exec"} <= set(argv)
    if "--image" in argv:
        path = Path(value("--image"))
        assert path.is_symlink() and path.read_bytes() == b"\xff\xd8\xffabc" and path.suffix == ".jpeg"
    reply = answer(data)
    if mode() == "limit":
        send(type="turn.failed", error={"message": "You have hit your limit\n{resets 3pm}"})
        sys.exit()
    send(type="item.completed", item={"type": "agent_message", "text": reply})
    if mode() != "cut":
        send(type="turn.completed")
'''


class Listener:
    def __init__(self):
        self.heard = []

    def note(self, text):
        self.heard.append(text)

    def words(self, text):
        self.heard.append(text)

    def act(self, act):
        self.heard.append((act["kind"], act["name"]))


def wait_for(condition):
    for _ in range(300):
        if condition():
            return
        time.sleep(0.01)
    raise AssertionError("timed out")


def check_cli(name, folder):
    cli, mode, ready = folder / name, folder / "mode", folder / "ready"
    cli.write_text(CLI)
    cli.chmod(0o700)
    run = folder / "run"
    run.mkdir(exist_ok=True)
    (run / "cli.left").mkdir()
    with patch.object(engine, "bridge", side_effect=AssertionError("key requested")):
        adapter = engine.adapter_for({"engine": name, "binary": str(cli), "effort": "low"}, str(run), str(run / "manifest.json"))
    assert not list(run.iterdir()), "what a killed engine left behind is gone"
    adapter.set_commands({"theme_set": {"usage": "<name>"}})

    def started():
        return (folder / "started").read_text().split("\n")[:-1]

    def messages():
        return [json.loads(line) for line in (folder / "messages").read_text().splitlines()]

    # Claude Code is up before the first word; Codex is started for each step.
    adapter.ready()
    if name == "claude":
        wait_for((folder / "started").exists)
    image = b"\xff\xd8\xffabc" if name == "claude" or hasattr(os, "memfd_create") else None
    seen = {"text": "private view", "picture": image}
    ear = Listener()
    adapter.begin("private request", seen)
    turn = adapter.turn(ear)
    assert turn.stop == "ok" and turn.notes == ["Changing theme"], turn.message
    assert [(a["kind"], a["name"]) for a in turn.acts] == [("task", "task"), ("takumi", "theme_set")]
    assert turn.acts[1]["input"] == {"args": ["private command"]}
    # What it is about to do shows while the rest is still being written; the task's name does not count as that.
    assert ear.heard == (["Changing theme", ("task", "task"), ("takumi", "theme_set")] if name == "claude" else [])
    adapter.reply([dict(id="0", text="private reply", image=b"abc", error=False)],
                  dict(text="private view next view", picture=None), ["What next"])
    assert adapter.turn().text == "Complete"
    if name == "claude":
        assert len(started()) == 1 and len({m["pid"] for m in messages()}) == 1, "one process for the session"
        assert "private request" not in messages()[1]["text"] and "private command" not in messages()[1]["text"], "told only what is new"
    for problem in ("bad", "fail", "limit", "cut")[:4 if name == "codex" else 3]:
        adapter.begin("private request", seen)
        mode.write_text(problem)
        turn = adapter.turn()
        mode.unlink()
        assert turn.stop == "error" and not turn.acts and "private" not in turn.message
        assert problem != "limit" or turn.message == "{who} could not finish: You have hit your limit (resets 3pm)"
        assert adapter.child is None and not list(run.iterdir()), "nothing of a failed step stays"
    adapter.begin("private request", seen)
    assert adapter.turn().acts[1]["name"] == "theme_set"
    if name == "claude":
        # A new process is told the last steps in words; so is the one that takes over after many screens.
        assert "Complete" in messages()[-1]["text"] and "private command" in messages()[-1]["text"]
        before = len(started())
        adapter.LOOKS = 1
        adapter.begin("private request", seen)
        assert adapter.turn().acts and len(started()) == before + 1
        del adapter.LOOKS

    # The person says something new, or stops it, while it answers.
    root = engine.Engine(adapter, None, SimpleNamespace(Hands=lambda **kwargs: None), name, idle=5)
    root.locked = lambda: False
    for redirect in (True, False):
        adapter.begin("private request", seen)
        response = []

        def answer():
            try:
                response.append(root.model_turn())
            except (engine.Spoke, engine.Stopped) as why:
                response.append(type(why))
        thread = threading.Thread(target=answer, daemon=True)
        mode.write_text("wait")
        thread.start()
        wait_for(ready.exists)
        mode.unlink()
        if redirect:
            Path(root.path("inbox")).write_text("typed\tdo this instead\n")
        else:
            root.stopping = True
        thread.join(3)
        assert response == [engine.Spoke if redirect else engine.Stopped]
        wait_for(lambda: adapter.child is None and not list(run.iterdir()))
        ready.unlink()
        if redirect:
            assert not root.stopping and root.read_inbox() == [("typed", "do this instead")] and not root.read_inbox()
            Path(root.path("inbox")).unlink()
            adapter.begin("private request", seen)
            assert adapter.turn().acts[1]["name"] == "theme_set"
    adapter.close()
    for left in ("started", "messages"):
        (folder / left).unlink(missing_ok=True)


def check_early():
    '''A plan shown as it is written: never more than its note and its first act, and nothing that is not one.'''
    for text, want in (
            ('{"note":"A \\"b\\"","actions":[{"name":"part_press","input":{"part":"p1"}},{"name":"part_press","input":{"part":"p2"}}]}', ['A "b"', ("part", "press")]),
            ('{"text":"Hello","actions":[]}', []),
            ('{"actions" : [ {"name":"name_task","input":{"name":"x"}} ] }', [("task", "task")]),
            ('{"actions":[{"name":"shell","input":{}},{"name":"part_press","input":{"part":"p1"}}]}', []),
            ('Sure! {"note":"x"', ["x"])):
        ear = Listener()
        early = Early(ear, {})
        for c in text:
            early.more(c)
        assert ear.heard == want, (text, ear.heard)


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
    assert [root.items["t"][key] for key in ("x", "y", "w", "h")] == [859, 534, 202, 34]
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
        result, said = results.pop()
        assert "pressed something" not in result[0]["text"]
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


def check_stays():
    """What goes wrong inside Hands is said, and leaves it on: a fault of its own, a key that is refused or cannot be read."""
    folder = Path(engine.run_dir())
    state = lambda: json.loads((folder / "state.json").read_text())
    made = []

    class Asked:
        def __init__(self, turn): self.turn_ = turn
        def begin(self, text, look): pass
        def turn(self, on=None): return self.turn_()
        def cancel(self): pass

    def make(_):
        made.append(1)
        return [None, Asked(lambda: engine.models.Turn(stop="error", status=401)), Asked(lambda: engine.models.Turn(text="Here."))][min(len(made), 3) - 1]
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "inbox").write_text("")
    root = engine.Engine(None, None, SimpleNamespace(Hands=lambda **kwargs: SimpleNamespace(close=lambda: None)), "anthropic", idle=30, make=make)
    root.locked, root.load_manifest, root.glance = lambda: False, lambda: None, lambda: None
    root.look_now = lambda: {"text": "", "picture": None}
    root.say.read = lambda: {}
    t = threading.Thread(target=root.run, daemon=True)
    t.start()
    wait_for(lambda: made == [1] and root.ready.is_set())
    assert t.is_alive() and state()["on"]
    with (folder / "inbox").open("a") as f: f.write("typed\tfirst\n")
    wait_for(lambda: "did not accept the key" in state()["words"] and state()["mode"] == "listening")
    assert state()["on"] and state()["wrong"] and len(made) == 2
    with (folder / "inbox").open("a") as f: f.write("typed\tsecond\n")
    wait_for(lambda: state()["words"] == "Here." and state()["mode"] == "listening")
    assert not state()["wrong"] and len(made) == 3
    root.look_now = lambda: 1 / 0
    with (folder / "inbox").open("a") as f: f.write("typed\tthird\n")
    wait_for(lambda: "Something went wrong in Hands" in state()["words"] and state()["mode"] == "listening")
    assert t.is_alive() and state()["on"] and state()["wrong"]
    assert "ZeroDivisionError" in Path(root.rec.path).read_text()
    root.stop("idle")
    t.join(5)
    assert not t.is_alive() and (folder / "ended").read_text() == "idle\n" and not state()["on"]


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
    check_early()
    check_cli("claude", Path(tmp))
    check_cli("codex", Path(tmp))
    check_engine()
    check_stays()
print("   Hands harnesses, plan validation, cancellation, teaching and session checks passed")
