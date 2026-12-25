#!/usr/bin/env python3
"""Checks for lib/hands/models.py: what Hands sends each engine and what it makes of the answers, against recorded
ones and a server of its own on this computer. Nothing leaves it. Run by test/hands."""
import base64
import json
import os
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib", "hands"))
import models  # noqa: E402

fail = []


def ok(name, cond):
    if not cond:
        fail.append(name)


JPEG = b"\xff\xd8\xff\xe0 a picture"
PNG = b"\x89PNG\r\n\x1a\n a picture"
TAKUMI = [{"name": "theme_set", "description": "Switch to a theme.", "input_schema": {"type": "object", "properties": {"args": {"type": "array"}}}}]
SEEN = {"text": "Screen eDP-1", "picture": JPEG}
AGAIN = {"text": "Screen eDP-1 again", "picture": JPEG}
models.WAITS = (0, 0)          # a busy service is asked again at once here


def b64(data):
    return base64.b64encode(data).decode()


class Listener:
    def __init__(self):
        self.heard = []

    def note(self, text):
        self.heard.append(("note", text))

    def words(self, text):
        self.heard.append(("words", text))

    def act(self, act):
        self.heard.append(("act", act["name"]))


class Service:
    """A recorded service: each request answered with the next of its answers, the last one again when they run out. An
    answer is (status, dict) or a dict, meaning 200."""

    def __init__(self, *answers):
        self.answers, self.sent = list(answers), []

    def __call__(self, url, headers, body, feed=None, dropped=None):
        self.sent.append((url, headers, json.loads(body)))
        a = self.answers.pop(0) if len(self.answers) > 1 else self.answers[0]
        a = a() if callable(a) else a
        status, data = a if isinstance(a, tuple) else (200, a)
        return status, json.dumps(data).encode()

    def body(self, n=-1):
        return self.sent[n][2]


def says(text="Done.", id_="msg_x", **more):
    return {"id": id_, "content": [{"type": "text", "text": text}], "stop_reason": "end_turn", **more}


def calls(*names, id_="msg_c", before=()):
    return {"id": id_, "stop_reason": "tool_use", "content": list(before) + [
        {"type": "tool_use", "id": "toolu_%s" % n, "name": n, "input": {"part": "p1"}} for n in names]}


def error(status, code="", message="no"):
    return status, {"type": "error", "error": {"type": "invalid_request_error", "message": message, "details": {"error_code": code}}}


def result(name, **more):
    return {"id": "toolu_%s" % name, "text": "OK", "error": False, "image": None, **more}


# --- 1. Claude: the first request and the answer to it.
answer = {"id": "msg_01", "type": "message", "role": "assistant", "stop_reason": "tool_use", "content": [
    {"type": "thinking", "thinking": "Opening the menu", "signature": "sig"},
    {"type": "text", "text": "On it."},
    {"type": "tool_use", "id": "toolu_1", "name": "left_click", "toolset_name": "computer", "input": {"coordinate": [512, 742], "text": "shift"}},
    {"type": "tool_use", "id": "toolu_2", "name": "scroll", "toolset_name": "computer", "input": {"coordinate": [500, 400], "scroll_direction": "up", "scroll_amount": 2}},
    {"type": "tool_use", "id": "toolu_3", "name": "part_fill", "input": {"part": "p3", "text": "Lunch"}},
    {"type": "tool_use", "id": "toolu_4", "name": "theme_set", "input": {"args": ["ember"]}},
    {"type": "tool_use", "id": "toolu_5", "name": "zoom", "toolset_name": "computer", "input": {"region": [0, 0, 100, 80]}},
    {"type": "tool_use", "id": "toolu_6", "name": "name_task", "input": {"name": "Making it bold"}}]}
web = Service(answer)
a = models.Anthropic("sk-ant-x", "claude-opus-5-6", TAKUMI, transport=web)
a.begin("make it bold", SEEN)
t = a.turn()
url, h, b = web.sent[0]
ok("claude: the Messages API", url == "https://api.anthropic.com/v1/messages")
ok("claude: headers", h["x-api-key"] == "sk-ant-x" and h["anthropic-version"] == "2026-10-21"
   and h["anthropic-beta"] == "thinking-display-updates-2026-08-18,message-threads-2026-08-12,server-side-fallback-2026-07-01")
ok("claude: the computer use toolset, zoom among it, no name, no display size", b["tools"][0] == {"type": "computer_toolset_20260801", "configs": {
    m: {"enabled": False} for m in ("left_mouse_down", "left_mouse_up", "hold_key")}})
own = [x["name"] for x in b["tools"][1:len(models.HANDS_TOOLS) + 1]]
ok("claude: Hands' tools and Takumi's beside it", own == [x[0] for x in models.HANDS_TOOLS] and b["tools"][-1]["name"] == "theme_set")
ok("claude: Takumi's commands are searched, Hands' own tools are not", b["tools"][-2]["name"] == "tool_search_tool_bm25" and b["tools"][-1]["defer_loading"] is True
   and "defer_loading" not in b["tools"][1] and "searching your tools" in b["system"][0]["text"])
ok("claude: model, effort, adaptive thinking with updates, streamed", b["model"] == "claude-opus-5-6" and b["output_config"] == {"effort": "medium"}
   and b["thinking"] == {"type": "adaptive", "display": "updates"} and b["tool_choice"] == {"type": "auto"} and b["stream"] is True)
ok("claude: the system prompt and each round cached, no more than four marks", b["system"][0]["cache_control"] == {"type": "ephemeral"} == b["cache_control"]
   and json.dumps(b).count("cache_control") <= 4)
ok("claude: a thread begun, another model where this one declines", b["thread"] == {"type": "create"} and b["fallbacks"] == "default")
ok("claude: no sampling settings", not any(k in b for k in ("temperature", "top_p", "top_k")))
m0 = b["messages"][0]["content"]
ok("claude: the instruction, the parts and the screenshot", m0[0]["text"] == "make it bold" and m0[1]["text"] == "Screen eDP-1"
   and m0[2]["source"] == {"type": "base64", "media_type": "image/jpeg", "data": b64(JPEG)})
ok("claude: acts", [(x["kind"], x["name"]) for x in t.acts] == [("computer", "click"), ("computer", "scroll"), ("part", "fill"), ("takumi", "theme_set"),
                                                                 ("computer", "zoom"), ("task", "task")])
ok("claude: a click in screenshot pixels with its modifier", t.acts[0]["input"] == {"x": 512, "y": 742, "button": "left", "count": 1, "mods": ["shift"]})
ok("claude: scroll up two notches", t.acts[1]["input"]["dy"] == -2 and t.acts[1]["input"]["dx"] == 0)
ok("claude: words and notes", t.text == "On it." and t.notes == ["Opening the menu"])
a.reply([{"id": "toolu_1", "text": "OK", "error": False, "image": None, "toolset": True},
         {"id": "toolu_2", "text": "", "error": False, "image": PNG, "toolset": True},
         {"id": "toolu_3", "text": "No such part.", "error": True, "image": None},
         {"id": "toolu_4", "text": "Theme is ember", "error": False, "image": None},
         {"id": "toolu_5", "text": "", "error": False, "image": JPEG, "toolset": True},
         {"id": "toolu_6", "text": "OK", "error": False, "image": None}], AGAIN, ["the other one"])
a.turn()
b2 = web.body()
ok("claude: the next round sends only what is new", b2["thread"] == {"type": "continue", "previous_message_id": "msg_01"} and "system" not in b2 and "tools" not in b2
   and [m["role"] for m in b2["messages"]] == ["user"])
ok("claude: what a thread keeps the same is the same", all(b[k] == b2[k] for k in ("model", "tool_choice", "thinking", "output_config", "cache_control", "fallbacks"))
   and web.sent[1][1]["anthropic-beta"] == h["anthropic-beta"])
ok("claude: our own copy keeps the answer whole, thinking and all", a.messages[1] == {"role": "assistant", "content": answer["content"]})
res = b2["messages"][0]["content"]
ok("claude: a result for every call, in one message", [r.get("tool_use_id") for r in res[:6]] == ["toolu_%d" % i for i in range(1, 7)])
ok("claude: toolset results echo toolset_name, only theirs", all(res[i]["toolset_name"] == "computer" for i in (0, 1, 4)) and not any("toolset_name" in res[i] for i in (2, 3, 5)))
ok("claude: a picture asked for is an image, of the kind it is", res[1]["content"][0]["source"]["media_type"] == "image/png")
ok("claude: an error is marked, in words only", res[2]["is_error"] is True and res[2]["content"] == "No such part.")
ok("claude: what the acts led to is in the last result: its words, the screen, the picture",
   [c.get("text", c["type"]) for c in res[5]["content"]] == ["OK", "Screen eDP-1 again", "image"])
ok("claude: the person's words stand on their own", res[6] == {"type": "text", "text": "The person says: the other one"} and len(res) == 7)

# Every act failed: the last says so in its words, and still carries the screen.
web = Service(calls("part_press", "part_fill"), says())
a = models.Anthropic("k", "claude-opus-5-6", [], transport=web)
a.begin("press them", SEEN)
a.turn()
a.reply([result("part_press", error=True, text="Gone."), result("part_fill", error=True, text="Not done: gone.")], AGAIN, [])
a.turn()
res = web.body()["messages"][0]["content"]
ok("claude: when all failed the last result has the reason and the screen", res[0]["is_error"] and "is_error" not in res[1]
   and [c.get("text", c["type"]) for c in res[1]["content"]] == ["Not done: gone.", "Screen eDP-1 again", "image"])

# An answer that searched and acted at once may only be answered with results: the person's words go into the last, marked.
search = {"type": "server_tool_use", "id": "srvtoolu_1", "name": "tool_search_tool_bm25", "input": {"query": "theme"}}
for paused in (False, True):
    first = [{"id": "msg_p", "content": [search], "stop_reason": "pause_turn"}, calls("theme_set")] if paused else [calls("theme_set", before=[search])]
    web = Service(*first, says())
    a = models.Anthropic("k", "claude-opus-5-6", TAKUMI, transport=web)
    a.begin("ember", SEEN)
    ok("claude: a search and an act", [x["name"] for x in a.turn().acts] == ["theme_set"])
    a.reply([result("theme_set", text="Theme is ember")], AGAIN, ["(typed) no, dawn"])
    a.turn()
    res = web.body()["messages"][0]["content"]
    words = [c.get("text", c["type"]) for c in res[0]["content"]]
    ok("claude: only results answer a search and an act%s" % (", paused between" if paused else ""), [r["type"] for r in res] == ["tool_result"]
       and words == ["Theme is ember", "%s The person says: (typed) no, dawn" % a.mark, "Screen eDP-1 again", "image"])
    ok("claude: the mark is told where no page can write", a.mark in web.body(0)["system"][1]["text"] and len(a.mark) >= 8)
    ok("claude: a turn that paused goes on with nothing new", not paused or (web.body(1)["messages"] == [] and web.body(1)["thread"]["previous_message_id"] == "msg_p"))
ok("claude: each session has its own mark", a.mark != models.Anthropic("k", "m", []).mark)

# Models that take less.
for model, thinking, beta, falls, limits in (
        ("claude-haiku-5-5", {"type": "adaptive"}, "message-threads-2026-08-12", False, (2576, 4784)),
        ("claude-opus-5", {"type": "adaptive"}, "message-threads-2026-08-12,server-side-fallback-2026-07-01", True, (2576, 4784)),
        ("claude-sonnet-4-6", {"type": "adaptive"}, "message-threads-2026-08-12", False, (1568, 1568)),
        ("claude-opus-4-7", {"type": "adaptive"}, "message-threads-2026-08-12", False, (2576, 4784)),
        ("claude-sonnet-4-20250514", {"type": "adaptive"}, "message-threads-2026-08-12", False, (1568, 1568))):
    web = Service(says())
    m = models.Anthropic("k", model, [], transport=web, effort="low")
    m.begin("hello", None)
    m.turn()
    b = web.body()
    ok("claude: %s is asked only for what it does" % model, b["thinking"] == thinking and web.sent[0][1]["anthropic-beta"] == beta and ("fallbacks" in b) == falls
       and m.limits == limits and b["output_config"] == {"effort": "low"} and b["tools"][0]["type"] == "computer_toolset_20260801" and "searching your tools" not in b["system"][0]["text"])

# --- 2. When the service cannot go on.
def started(*then):
    """An adapter one round in: a call answered, its result about to go out."""
    web = Service(calls("part_press", id_="msg_1"), *then)
    a = models.Anthropic("k", "claude-opus-5-6", [], transport=web)
    a.begin("press it", SEEN)
    a.turn()
    a.reply([result("part_press", did="Hands pressed Bold in Geary")], AGAIN, [])
    return web, a

for code in models.Anthropic.LOST:
    web, a = started(error(404 if code == "thread_not_found" else 400, code), says(id_="msg_2"), says(id_="msg_3"))
    t = a.turn()
    b = web.body()
    ok("claude: %s: everything sent again, in a new thread" % code, t.text == "Done." and len(web.sent) == 3 and b["thread"] == {"type": "create"}
       and len(b["messages"]) == 3 and "system" in b and "tools" in b)
    a.begin("and now", SEEN)
    a.turn()
    ok("claude: and it goes on from there", web.body()["thread"] == {"type": "continue", "previous_message_id": "msg_2"} and len(web.body()["messages"]) == 1)
web, a = started(error(404, "thread_not_found"), says(id_="msg_2"), error(404, "thread_not_found"), says(id_="msg_3"), says(id_="msg_4"))
a.turn()
a.begin("and now", SEEN)
ok("claude: lost again at once: from then on whole, with no thread", a.turn().text == "Done." and "thread" not in web.body() and len(web.body()["messages"]) == 5
   and "message-threads" not in web.sent[-1][1]["anthropic-beta"])
a.begin("and again", SEEN)
a.turn()
ok("claude: and it stays so", "thread" not in web.body() and len(web.body()["messages"]) == 7)
web, a = started(error(400, "thread_unsupported_request"), says())
ok("claude: no threads for this account: the rest is kept", a.turn().text == "Done." and "thread" not in web.body() and web.body()["fallbacks"] == "default")
web, a = started(error(400, "", "fallbacks: not permitted"), says(), says())
ok("claude: an extra it will not take: asked plainly", a.turn().text == "Done." and "thread" not in web.body() and "fallbacks" not in web.body()
   and web.sent[-1][1]["anthropic-beta"] == "thinking-display-updates-2026-08-18")
a.begin("next", SEEN)
a.turn()
ok("claude: and plainly from then on", "thread" not in web.body() and "fallbacks" not in web.body() and len(web.sent) == 4)
web, a = started(error(400, "", "messages: too odd"), error(400, "", "messages: too odd"), says())
t = a.turn()
ok("claude: when the extras were not it, the reason is told and they stay", t.stop == "error" and t.status == 400 and t.message == "messages: too odd" and a.threaded and a.fallbacks)
web, a = started((529, {}), (500, {}), says())
ok("claude: a busy service is asked again", a.turn().text == "Done." and len(web.sent) == 4 and all(x[2].get("thread", {}).get("type") == "continue" for x in web.sent[1:]))
web, a = started((503, {}))
t = a.turn()
ok("claude: three times, no more", t.stop == "error" and t.status == 503 and len(web.sent) == 4)
a.begin("try again", {"text": "Screen, later", "picture": PNG})
last = a.messages[-1]["content"]
ok("claude: a look nobody read is not sent again beside the new one", len(a.messages) == 3 and [c.get("text", c["type"]) for c in last[0]["content"]] == ["OK", "Screen, later", "image"]
   and last[0]["content"][2]["source"]["media_type"] == "image/png" and last[1]["text"] == "try again")
web = Service((401, {"error": {"type": "authentication_error", "message": "invalid x-api-key"}}))
t = models.Anthropic("k", "m", [], transport=web).turn()
ok("claude: a refused key", t.stop == "error" and t.status == 401 and t.message == "invalid x-api-key" and len(web.sent) == 1)
ok("claude: something that is not an answer", models.Anthropic("k", "m", [], transport=Service({"hello": 1})).turn().message == "not an answer")

# --- 3. When it declines.
no = {"id": "msg_no", "content": [], "stop_reason": "refusal"}
web, a = started(no, says(id_="msg_2"), says(id_="msg_3"))
ok("claude: declined on a thread: another model is asked, with everything and no thread", a.turn().text == "Done." and "thread" not in web.body() and web.body()["fallbacks"] == "default"
   and len(web.body()["messages"]) == 3)
a.begin("go on", SEEN)
a.turn()
ok("claude: then a new thread with everything", web.body()["thread"] == {"type": "create"} and len(web.body()["messages"]) == 5)
web, a = started(no, no, says())
ok("claude: declined by all", a.turn().stop == "refusal")
last = a.messages[-1]["content"]
ok("claude: what was declined is not sent again: only the results its calls need", len(a.messages) == 3 and last == [
    {"type": "tool_result", "tool_use_id": "toolu_part_press", "content": [{"type": "text", "text": "OK"}]}])
a.begin("something else", AGAIN)
ok("claude: the next instruction goes on from there", a.turn().text == "Done." and web.body()["thread"] == {"type": "create"}
   and [c.get("text", c["type"]) for c in web.body()["messages"][-1]["content"][0]["content"]] == ["OK", "Screen eDP-1 again", "image"])
web = Service(no)
a = models.Anthropic("k", "claude-haiku-5-5", [], transport=web)
a.begin("bad words", SEEN)
ok("claude: declined at once, nothing of it is kept", a.turn().stop == "refusal" and a.messages == [] and len(web.sent) == 1)

# Another model took over in the middle: only the words before the change go back, and the thread does not have it.
took = {"id": "msg_f", "stop_reason": "tool_use", "usage": {"iterations": [{"type": "message"}, {"type": "fallback_message"}]}, "content": [
    {"type": "thinking", "thinking": "", "signature": "s1"}, {"type": "text", "text": "First"}, {"type": "tool_use", "id": "toolu_x", "name": "part_press", "input": {}},
    {"type": "fallback", "model": "claude-opus-4-8"}, {"type": "thinking", "thinking": "", "signature": "s2"},
    {"type": "tool_use", "id": "toolu_part_press", "name": "part_press", "input": {"part": "p1"}}]}
web = Service(took, says())
a = models.Anthropic("k", "claude-opus-5-6", [], transport=web)
a.begin("press", SEEN)
t = a.turn()
ok("claude: after a change of model only its own calls are done", [x["id"] for x in t.acts] == ["toolu_part_press"] and t.text == "First")
a.reply([result("part_press")], AGAIN, [])
a.turn()
ok("claude: the answer goes back as documented, whole again", [c["type"] for c in web.body()["messages"][1]["content"]] == ["text", "fallback", "thinking", "tool_use"]
   and web.body()["thread"] == {"type": "create"})

# --- 4. The person says something new while the answer is on its way.
gate, entered = threading.Event(), threading.Event()
def slow():  # noqa: E302
    entered.set()
    gate.wait(5)
    return calls("part_fill", id_="msg_late")
web, a = started(slow, says(id_="msg_now"))
box = {}
th = threading.Thread(target=lambda: box.update(turn=a.turn()))
th.start()
entered.wait(5)
a.cancel()
a.begin("(typed) no, the other one", {"text": "Screen now", "picture": JPEG})
gate.set()
th.join(5)
ok("claude: the answer nobody waits for is dropped whole", box.get("turn", 1) is None and len(a.messages) == 3)
ok("claude: the new words are asked at once, with everything", a.turn().text == "Done." and web.body()["thread"] == {"type": "create"}
   and [c.get("text", c["type"]) for c in web.body()["messages"][-1]["content"][0]["content"]] == ["OK", "Screen now", "image"]
   and web.body()["messages"][-1]["content"][1]["text"] == "(typed) no, the other one")

# --- 5. A long session goes on in a new conversation, told what came before.
web, a = started(says("It is bold."), says("Red."), says())
a.turn()
a.MANY = 2
a.begin("(typed) now red", SEEN)
a.turn()
b = web.body()
told = b["messages"][0]["content"][0]["text"]
ok("claude: a full conversation is begun anew, in words", len(b["messages"]) == 1 and b["thread"] == {"type": "create"} and "The person press it" in told
   and "Hands pressed Bold in Geary" in told and "You said: It is bold." in told and told.endswith("Now:\n(typed) now red") and json.dumps(b["messages"]).count('"image"') == 1)
web, a = started((413, {"error": {"type": "request_too_large", "message": "too large"}}), says())
ok("claude: too much for one request", a.turn().status == 413 and a.full)
a.begin("(typed) go on", SEEN)
ok("claude: and the next begins anew", a.turn().text == "Done." and len(web.body()["messages"]) == 1)

# --- 6. The answer as it comes: words, notes and the first act told early, the same answer put together at the end.
def events(content, stop="tool_use", id_="msg_s", size=7):
    """An answer as the service streams it, in pieces of `size` characters."""
    out = [{"type": "message_start", "message": {"id": id_, "type": "message", "role": "assistant", "content": [], "usage": {"input_tokens": 5}}}, {"type": "ping"}]
    for i, c in enumerate(content):
        kind = c["type"]
        empty = {"text": {"text": ""}, "thinking": {"thinking": "", "signature": ""}, "tool_use": {"input": {}}}.get(kind, {})
        out.append({"type": "content_block_start", "index": i, "content_block": {**c, **empty}})
        field, delta = {"text": ("text", "text_delta"), "thinking": ("thinking", "thinking_delta"), "tool_use": ("partial_json", "input_json_delta")}.get(kind, ("", ""))
        whole = json.dumps(c["input"]) if kind == "tool_use" else c.get(field, "")
        for n in range(0, len(whole), size):
            out.append({"type": "content_block_delta", "index": i, "delta": {"type": delta, field: whole[n:n + size]}})
        if kind == "thinking":
            out.append({"type": "content_block_delta", "index": i, "delta": {"type": "signature_delta", "signature": c["signature"]}})
        out.append({"type": "content_block_stop", "index": i})
    return out + [{"type": "message_delta", "delta": {"stop_reason": stop}, "usage": {"output_tokens": 9}}, {"type": "message_stop"}]


def put_together(events_, on=None):
    a = models.Answer(on or models.QUIET)
    for e in events_:
        a.feed(e)
    return a.result()


ear = Listener()
status, out = put_together(events(answer["content"]), ear)
ok("stream: the same answer as whole", status == 200 and out["content"] == answer["content"] and out["id"] == "msg_s" and out["stop_reason"] == "tool_use")
ok("stream: notes and words grow as they come", ("note", "Opening") in ear.heard and ("note", "Opening the menu") in ear.heard and ("words", "On it.") in ear.heard)
ok("stream: only the first act is told early", [x for x in ear.heard if x[0] == "act"] == [("act", "click")])
ear = Listener()
put_together(events([
    {"type": "tool_use", "id": "a", "name": "name_task", "input": {"name": "Making it bold"}},
    {"type": "tool_use", "id": "b", "name": "part_press", "input": {"part": "p2"}},
    {"type": "tool_use", "id": "c", "name": "part_press", "input": {"part": "p3"}}]), ear)
ok("stream: the task's name does not count as the first act", [x for x in ear.heard if x[0] == "act"] == [("act", "task"), ("act", "press")])
ok("stream: cut off before its end is no answer", put_together(events(answer["content"])[:-1])[0] == 0)
broken = events([{"type": "tool_use", "id": "a", "name": "part_press", "input": {"part": "p2"}}])
broken = [e for e in broken if not (e["type"] == "content_block_delta" and e["delta"]["partial_json"].endswith("}"))]
ear = Listener()
ok("stream: a call cut off half way does not run", put_together(broken, ear)[0] == 0 and ear.heard == [])
broken[-2]["delta"]["stop_reason"] = "max_tokens"
ok("stream: an answer that ran out of room is told as that", put_together(broken)[0] == 200)
for kind, want in (("overloaded_error", 529), ("rate_limit_error", 429), ("api_error", 500), ("invalid_request_error", 400)):
    ok("stream: %s in the middle" % kind, put_together(events(answer["content"])[:9] + [{"type": "error", "error": {"type": kind, "message": "m"}}])[0] == want)

# --- 7. The wire itself, against a server on this computer.
class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    opened, posts, plan, stop = 0, [], [], threading.Event()

    def setup(self):
        super().setup()
        Handler.opened += 1

    def log_message(self, *args):
        pass

    def chunk(self, data):
        self.wfile.write(b"%x\r\n%s\r\n" % (len(data), data))
        self.wfile.flush()

    def do_POST(self):
        body = self.rfile.read(int(self.headers["content-length"]))
        Handler.posts.append((self.path, self.headers.get("x-api-key"), json.loads(body)))
        what = Handler.plan.pop(0) if Handler.plan else (500, {"error": {"message": "nothing planned for %r" % body[:200]}})
        if what in ("stream", "endless"):
            self.send_response(200)
            self.send_header("content-type", "text/event-stream; charset=utf-8")
            self.send_header("transfer-encoding", "chunked")
            self.end_headers()
            raw = [b"event: %s\r\ndata: %s\r\n\r\n" % (e["type"].encode(), json.dumps(e).encode()) for e in events(answer["content"], id_="msg_%d" % len(Handler.posts))]
            if what == "endless":
                self.chunk(b"".join(raw[:9]))
                try:
                    for _ in range(100):
                        self.chunk(b'event: ping\ndata: {"type": "ping"}\n\n')
                        if Handler.stop.wait(0.05):
                            break
                except OSError:
                    pass
                self.close_connection = True
                return
            raw = b"".join(raw)
            for i in range(0, len(raw), 333):
                self.chunk(raw[i:i + 333])
            self.chunk(b"")
        else:
            data = json.dumps(what[1]).encode()
            self.send_response(what[0])
            self.send_header("content-length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            if len(what) > 2:             # hangs up after answering, saying nothing about it
                self.close_connection = True


class Local(models.Anthropic):
    pass


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.daemon_threads = True
threading.Thread(target=server.serve_forever, daemon=True).start()
for name in ("http_proxy", "HTTP_PROXY", "all_proxy", "ALL_PROXY"):
    os.environ.pop(name, None)
Local.url = "http://127.0.0.1:%d/v1/messages" % server.server_address[1]
a = Local("sk-ant-wire", "claude-opus-5-6", TAKUMI)
Handler.plan[:] = ["stream", "stream", (401, {"error": {"message": "bad key"}}), (200, says(), "hang up"), "stream"]
a.begin("make it bold", SEEN)
ear = Listener()
t = a.turn(ear)
ok("wire: a streamed answer, whole", [x["name"] for x in t.acts] == ["click", "scroll", "fill", "theme_set", "zoom", "task"] and t.text == "On it." and ("act", "click") in ear.heard)
ok("wire: the key goes in its header", Handler.posts[0][:2] == ("/v1/messages", "sk-ant-wire"))
a.begin("again", SEEN)
ok("wire: the next goes on from it", a.turn().text == "On it." and Handler.posts[1][2]["thread"]["previous_message_id"] == "msg_1")
ok("wire: a refusal of the key is read as it is", (lambda t: (t.status, t.message))(a.turn()) == (401, "bad key"))
ok("wire: one connection for all three", Handler.opened == 1)
ok("wire: an answer in one piece", a.turn().text == "Done.")
time.sleep(0.1)
ok("wire: a connection closed since is opened anew, unseen", a.turn().text == "On it." and Handler.opened == 2)
Handler.plan[:] = ["endless", "stream"]
box = {}
th = threading.Thread(target=lambda: box.update(turn=a.turn(), at=time.monotonic()))
th.start()
time.sleep(0.3)
asked = time.monotonic()
a.cancel()
th.join(5)
Handler.stop.set()
ok("wire: an answer dropped half way ends at once", box.get("turn", 1) is None and box["at"] - asked < 0.5)
ok("wire: and the next is asked on a new connection", a.turn().text == "On it." and Handler.opened == 3)
server.shutdown()
server.server_close()
ok("wire: nothing there", models.http_post(Local.url.replace("127.0.0.1", "localhost"), {}, b"{}") == (0, b""))

# --- 8. OpenAI: a recorded Responses answer with a computer call of four actions and a function call.
answer = {"id": "resp_1", "status": "completed", "output": [
    {"type": "reasoning", "id": "rs_1", "summary": [{"type": "summary_text", "text": "Finding the field"}]},
    {"type": "computer_call", "id": "cu_1", "call_id": "call_1", "status": "completed", "pending_safety_checks": [],
     "actions": [{"type": "click", "button": "left", "x": 405, "y": 157, "keys": ["SHIFT"]}, {"type": "keypress", "keys": ["CTRL", "ENTER"]},
                 {"type": "scroll", "x": 10, "y": 10, "scroll_x": 0, "scroll_y": 300}, {"type": "drag", "path": [{"x": 1, "y": 2}, {"x": 3, "y": 4}]}]},
    {"type": "function_call", "id": "fc_1", "call_id": "call_2", "name": "part_press", "arguments": "{\"part\": \"p2\"}"},
    {"type": "message", "role": "assistant", "content": [{"type": "output_text", "text": "Pressing it."}]}]}
web = Service(answer)
o = models.OpenAI("sk-openai-x", "gpt-6.2-sol", [{"type": "function", "function": {"name": "theme_set", "description": "d", "parameters": {"type": "object"}}}], transport=web)
o.begin("make it bold", SEEN)
t = o.turn()
url, h, b = web.sent[0]
ok("openai: the Responses API", url == "https://api.openai.com/v1/responses" and h["Authorization"] == "Bearer sk-openai-x")
ok("openai: the computer tool, functions flat beside it", b["tools"][0] == {"type": "computer"} and b["tools"][1]["type"] == "function" and b["tools"][1]["name"] == "name_task"
   and b["tools"][-1] == {"type": "function", "name": "theme_set", "description": "d", "parameters": {"type": "object"}, "strict": False})
ok("openai: instructions, reasoning, no previous response the first time", b["instructions"].startswith("You are Hands") and b["reasoning"] == {"effort": "medium"} and "previous_response_id" not in b)
u = b["input"][0]["content"]
ok("openai: the instruction, the parts and the screenshot", u[0] == {"type": "input_text", "text": "make it bold"} and u[2]["type"] == "input_image" and u[2]["image_url"].startswith("data:image/jpeg;base64,"))
ok("openai: acts", [(x["kind"], x["name"]) for x in t.acts] == [("computer", "click"), ("computer", "keys"), ("computer", "scroll"), ("computer", "drag"), ("part", "press")])
ok("openai: a click with its key held", t.acts[0]["input"] == {"x": 405, "y": 157, "button": "left", "count": 1, "mods": ["shift"]} and t.acts[0]["call"] == "call_1")
ok("openai: keys in Hands' names", t.acts[1]["input"]["combo"] == "ctrl+Return")
ok("openai: scroll in notches, drag as a path", t.acts[2]["input"]["dy"] == 3 and t.acts[3]["input"]["path"] == [[1, 2], [3, 4]])
ok("openai: words and notes", t.text == "Pressing it." and t.notes == ["Finding the field"])
results = [dict(id=x["id"], text="OK", error=False, image=None, call=x["call"]) for x in t.acts[:4]] + [{"id": "call_2", "text": "OK", "error": False, "image": None}]
results[0]["acknowledged"] = [{"id": "cu_sc_1", "code": "malicious_instructions", "message": "m"}]
o.reply(results, {"text": "Screen eDP-1 again", "picture": PNG}, [])
web.answers = [{"id": "r", "output": [{"type": "message", "content": [{"type": "refusal", "refusal": "no"}]}]}, answer]
ok("openai: a refusal", o.turn().stop == "refusal")
b2 = web.body()
ok("openai: the next request goes on from the last", b2["previous_response_id"] == "resp_1")
items = b2["input"]
fco = [i for i in items if i.get("type") == "function_call_output"]
cco = [i for i in items if i.get("type") == "computer_call_output"]
ok("openai: one function output", fco == [{"type": "function_call_output", "call_id": "call_2", "output": "OK"}])
ok("openai: one screenshot for the whole computer call", len(cco) == 1 and cco[0]["call_id"] == "call_1" and cco[0]["output"]["type"] == "computer_screenshot"
   and cco[0]["output"]["image_url"].startswith("data:image/png") and cco[0]["output"]["detail"] == "original" and cco[0]["acknowledged_safety_checks"][0]["id"] == "cu_sc_1")
ok("openai: what Hands sees, without a second picture", items[-1]["role"] == "user" and all(c["type"] == "input_text" for c in items[-1]["content"]))
o.begin("something else", SEEN)
o.turn()
b3 = web.body()
ok("openai: after a refusal only the outputs still owed are sent again", b3["previous_response_id"] == "resp_1" and [i.get("type", i.get("role")) for i in b3["input"]]
   == ["function_call_output", "computer_call_output", "user"] and b3["input"][-1]["content"][0]["text"] == "something else")

# --- 9. Whatever an engine is given, it is told the same tools, each one turned into an act the loop knows.
kinds = {models.hands_act("x", n, {})["kind"] for n, _, _ in models.HANDS_TOOLS}
ok("a button with no name is pressed as what it is said to be", models.hands_act("x", "press_final", {"what": "Send", "x": 4, "y": 5})
   == {"id": "x", "kind": "computer", "name": "click", "input": {"x": 4, "y": 5, "button": "left", "count": 1, "final": "Send"}})
ok("every tool of Hands' own becomes an act", kinds == {"part", "draw", "task", "ask", "teach", "computer"} and models.hands_act("x", "sound_volume", None) == {"id": "x", "name": "sound_volume", "input": {}, "kind": "takumi"})
ok("every tool says what it needs", all(set(s["required"]) <= set(s["properties"]) and s["additionalProperties"] is False and d for _, d, s in models.HANDS_TOOLS))

# --- 10. A service that has not said a word yet: broken off, the request ends at once, on a new line and on a kept one.
class Mute(BaseHTTPRequestHandler):
    protocol_version, waits = "HTTP/1.1", 0

    def do_POST(self):
        self.rfile.read(int(self.headers["content-length"]))
        time.sleep(Mute.waits)
        try:
            self.send_response(200)
            self.send_header("content-length", "2")
            self.end_headers()
            self.wfile.write(b"{}")
        except OSError:
            pass

    def log_message(self, *a): pass


mute = ThreadingHTTPServer(("127.0.0.1", 0), Mute)
mute.daemon_threads = True
threading.Thread(target=mute.serve_forever, daemon=True).start()
there = "http://127.0.0.1:%d/v1" % mute.server_port
ok("an answer that is wanted comes whole", models.http_post(there, {}, b"{}", dropped=lambda: False) == (200, b"{}"))
for line in ("kept", "new"):
    if line == "new":
        models._kept.clear()
    Mute.waits, at = 6, time.monotonic()
    got = models.http_post(there, {}, b"{}", dropped=lambda: time.monotonic() - at > 0.2)
    ok("broken off before the first byte, on a %s line" % line, got == (0, b"") and time.monotonic() - at < 1)

for f in fail:
    print("hands: " + f)
sys.exit(1 if fail else 0)
