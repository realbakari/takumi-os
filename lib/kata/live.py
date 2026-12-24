"""What an assistant has written so far, for the person waiting. It follows the answer file while Claude Code
streams into it and prints one JSON object a line:

  {"phase": "thinking"}                 also "writing"
  {"file": "Main.qml", "add": "..."}    the next piece of that file ("" names a plain .kata draft)
  {"again": true}                       the answer began again: forget the pieces
  {"alive": true}                       something arrived, with nothing to show for it

Only for looking at. What is saved is read from the finished answer and checked whole (project.py)."""
import json
import os
import re
import sys
import time

EVERY = 0.3
PIECE = 200000


class Files:
    """The files in a JSON answer that is still arriving: {"title": "", "files": {"Main.qml": "..."}}."""

    def __init__(self):
        self.begin = ""
        self.kind = None      # "json", "text", or None while it cannot be told
        self.stack = []       # for each open { or [: [bracket, its key, a key comes next]
        self.text = None      # the string being read, as a list of pieces
        self.name = None      # the file that string is, None for any other
        self.escape = ""
        self.high = ""        # the first half of a letter written as two \\u

    def feed(self, text):
        out = []
        if self.kind is None:
            self.begin += text
            head = re.sub(r"^\s*(```[a-zA-Z]*\n)?\s*", "", self.begin)
            if not head or (head.startswith("`") and "\n" not in head):
                return out
            self.kind, text = ("json" if head[0] == "{" else "text"), head
        if self.kind == "text":
            return [("", text)]
        i = 0
        while i < len(text):
            c = text[i]
            if self.text is None:
                self.outside(c)
                i += 1
            elif self.escape:
                self.escape += c
                i += 1
                self.escaped(out)
            elif c == "\\":
                self.escape = c
                i += 1
            elif c == '"':
                self.close()
                i += 1
            else:
                end = i
                while end < len(text) and text[end] not in '"\\':
                    end += 1
                self.put(text[i:end], out)
                i = end
        return out

    def outside(self, c):
        if c in "{[":
            self.stack.append([c, None, c == "{"])
        elif c in "}]" and self.stack:
            self.stack.pop()
        elif c == "," and self.stack:
            self.stack[-1][2] = self.stack[-1][0] == "{"
        elif c == '"':
            self.text = []
            top = self.stack[-1] if self.stack else None
            inside = len(self.stack) == 2 and self.stack[0][1] == "files" and top[0] == "{"
            self.name = top[1] if inside and not top[2] else None

    def put(self, piece, out):
        if self.name is None:
            self.text.append(piece)
        else:
            out.append((self.name, piece))

    def escaped(self, out):
        if self.escape[1] != "u":
            self.put({"n": "\n", "t": "\t", "r": "\r", "b": "\b", "f": "\f"}.get(self.escape[1], self.escape[1]), out)
        elif len(self.escape) < 6:
            return
        else:
            try:
                code = int(self.escape[2:], 16)
            except ValueError:
                code = 0xFFFD
            if 0xD800 <= code < 0xDC00:
                self.high = code
            elif 0xDC00 <= code < 0xE000:
                self.put(chr(0x10000 + ((self.high - 0xD800) << 10) + code - 0xDC00) if self.high else "\ufffd", out)
                self.high = ""
            else:
                self.put(chr(code), out)
        self.escape = ""

    def close(self):
        top = self.stack[-1] if self.stack else None
        if self.name is None and top and top[2]:
            top[1], top[2] = "".join(self.text), False
        self.text = self.name = None


def say(**what):
    print(json.dumps(what, ensure_ascii=False), flush=True)


def main(path):
    files, phase, rest = Files(), "", b""
    begun = False
    # Held open: when the answer is done, the file at this path is another one (intent_claude).
    stream = open(path, "rb")
    parent = os.getppid()
    while True:
        # Read whole lines only; the last one may still be on its way.
        over = os.getppid() != parent or os.stat(path).st_ino != os.fstat(stream.fileno()).st_ino
        new = stream.read()
        *lines, rest = (rest + new).split(b"\n")
        pieces, was = [], phase
        for line in lines:
            try:
                got = json.loads(line)
                if got.get("type") == "result":
                    over = True
                    break
                event = got.get("event") or {}
                kind = event.get("type")
                delta = event.get("delta") or {}
            except (ValueError, AttributeError):
                continue
            if kind == "message_start":
                if begun:
                    files, pieces, begun = Files(), [], False
                    say(again=True)
                phase = "thinking"
            elif kind == "content_block_delta" and isinstance(delta.get("text"), str):
                begun, phase = True, "writing"
                for name, piece in files.feed(delta["text"]):
                    if pieces and pieces[-1][0] == name:
                        pieces[-1][1].append(piece)
                    else:
                        pieces.append((name, [piece]))
        if phase != was:
            say(phase=phase)
        for name, parts in pieces:
            text = "".join(parts)
            for i in range(0, max(1, len(text)), PIECE):
                say(file=name, add=text[i:i + PIECE])
        if new and not pieces and phase == was:
            say(alive=True)
        if over:
            return
        time.sleep(EVERY)


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except (OSError, KeyboardInterrupt):
        os._exit(0)
