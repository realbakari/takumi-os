# Drop: files handed to a phone, or taken from one, over the network you are both on, with nothing installed on
# the phone and no account anywhere. This computer opens one small page for a few minutes; a code on the
# screen is its address; the phone's camera opens it in its browser. bash starts it and python3 is the page's
# server (http.server, https://docs.python.org/3/library/http.server.html): bash cannot answer a browser.
#
# What keeps it yours: the address holds a key made new each time (72 random bits), and nothing is answered
# without it; only the files you offered are given, by number, never by a path a visitor names; what arrives
# goes to your Downloads under a name made safe; and it closes by itself. What it is not: sealed. It is plain
# HTTP, so someone else on the same network who can watch its traffic can read what passes. See docs/drop.md.

drop_port=${TAKUMI_DROP_PORT:-53319}
drop_room="${XDG_RUNTIME_DIR:-/tmp}/takumi/drop"       # the offer (a path a line) while a Drop is open
drop_minutes_default=10

# This computer's address on the network a phone would be on: the one the default route leaves by, else the
# first global one. Nothing when there is no network.
drop_address() {
  if [[ -n "${TAKUMI_DROP_ADDRESS:-}" ]]; then printf '%s\n' "$TAKUMI_DROP_ADDRESS"; return 0; fi
  local a
  a=$(ip -4 route get 192.0.2.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n 1)
  [[ -n "$a" ]] || a=$(ip -4 -o addr show scope global 2>/dev/null | awk '{ sub(/\/.*/, "", $4); print $4; exit }')
  [[ -n "$a" ]] && printf '%s\n' "$a"
}

# Where what arrives is put.
drop_arrivals() {
  local d="${TAKUMI_DROP_INTO:-}"
  [[ -n "$d" ]] || d=$(xdg-user-dir DOWNLOAD 2>/dev/null || true)
  [[ -n "$d" && "$d" != "$HOME" ]] || d="$HOME/Downloads"
  printf '%s\n' "$d"
}

# A code for a phone's camera, as rows of 1 and 0, a row a line; nothing without qrencode. It is made with the
# most correction a code can carry (level H: three tenths of it can be lost and it still reads), so the window
# can set Takumi's mark in its middle.
drop_code() {
  command -v qrencode >/dev/null || return 0
  printf '%s' "$1" | qrencode -l H -t ASCII -m 0 -o - 2>/dev/null | sed 's/##/1/g; s/  /0/g' || true
}

# Add files to the offer of the Drop that is open: each as a whole path, once. 1 when none is open.
drop_offer() {
  [[ -d "$drop_room" && -f "$drop_room/offer" ]] || return 1
  local f p
  for f in "$@"; do
    [[ -f "$f" && -r "$f" ]] || continue
    p=$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")
    grep -qxF -- "$p" "$drop_room/offer" 2>/dev/null || printf '%s\n' "$p" >> "$drop_room/offer"
  done
}

# Open the page and keep it until its time is up or it is stopped. $1 minutes, then the files offered (none: it
# only receives). It says what happens as lines of JSON:
#   {"event":"open","url":…,"address":…,"port":…,"until":<epoch>,"into":<folder>}
#   {"event":"offer","files":[{"n":1,"name":…,"size":…}]}          whenever the offer changes
#   {"event":"taking","who":…,"device":…,"n":…,"name":…,"sent":…,"size":…}   as a file goes, a few times a second
#   {"event":"taken","who":…,"device":…,"n":…,"name":…,"size":…}
#   {"event":"arriving","who":…,"device":…,"name":…,"got":…,"size":…}
#   {"event":"arrived","who":…,"device":…,"name":…,"saved":the name it got here,"size":…,"path":…}
#   {"event":"visit","who":…,"device":…}                             the page was opened
#   {"event":"closed","why":"time"|"stopped"}
# It closes too when whoever opened it is gone: the process named by TAKUMI_DROP_WATCH, else the one that ran
# the command. Exit 1 with no address, no python3, or the port taken.
drop_serve() {
  local minutes=$1 addr f p; shift
  command -v python3 >/dev/null || { echo "Drop needs python3" >&2; return 1; }
  addr=$(drop_address) || addr=""
  [[ -n "$addr" ]] || { echo "This computer is on no network a phone could reach" >&2; return 1; }
  mkdir -p "$drop_room"; chmod 700 "$drop_room" 2>/dev/null || true
  # One Drop at a time: opening a new one closes the one before.
  if drop_stop 2>/dev/null; then sleep 0.6; fi
  : > "$drop_room/offer"
  for f in "$@"; do
    [[ -f "$f" && -r "$f" ]] || continue
    p=$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")
    printf '%s\n' "$p" >> "$drop_room/offer"
  done
  DROP_ADDR=$addr DROP_PORT=$drop_port DROP_MINUTES=$minutes DROP_OFFER="$drop_room/offer" DROP_INTO=$(drop_arrivals) \
  DROP_WATCH=${TAKUMI_DROP_WATCH:-$PPID} DROP_KEY=${TAKUMI_DROP_KEY:-} DROP_MOST=${TAKUMI_DROP_MOST:-8589934592} \
    python3 -I - <<'PY'
import html, json, os, re, secrets, shutil, signal, sys, tempfile, threading, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from socketserver import TCPServer

E = os.environ
ADDR, PORT = E["DROP_ADDR"], int(E["DROP_PORT"])
KEY = E.get("DROP_KEY") or secrets.token_urlsafe(9)
OFFER, INTO, MOST = E["DROP_OFFER"], E["DROP_INTO"], int(E["DROP_MOST"])
WATCH = int(E.get("DROP_WATCH") or 0)
UMASK = os.umask(0)
os.umask(UMASK)
until = time.time() + 60 * float(E["DROP_MINUTES"])
said = threading.Lock()
busy = 0            # transfers in flight: the page stays open until they end
last_offer = None


def say(**what):
    with said:
        sys.stdout.write(json.dumps(what, ensure_ascii=False) + "\n")
        sys.stdout.flush()


def offer():
    """The files offered now: [(number, path, name, size)], and said whenever it changed."""
    global last_offer
    files = []
    try:
        with open(OFFER, encoding="utf-8", errors="surrogateescape") as f:
            paths = [line.rstrip("\n") for line in f if line.strip()]
    except OSError:
        paths = []
    for n, p in enumerate(paths, 1):
        try:
            files.append((n, p, os.fsencode(os.path.basename(p)).decode("utf-8", "replace"), os.path.getsize(p)))
        except OSError:
            pass
    shape = [(n, p, s) for n, p, _, s in files]
    if shape != last_offer:
        last_offer = shape
        say(event="offer", files=[{"n": n, "name": name, "size": size} for n, _, name, size in files])
    return files


def device(agent):
    for word, name in (("iPhone", "iPhone"), ("iPad", "iPad"), ("Android", "Android phone"), ("Macintosh", "Mac"),
                       ("Windows", "Windows computer"), ("CrOS", "Chromebook"), ("Linux", "Linux computer")):
        if word in agent:
            return name
    return "device"


def size_words(b):
    for unit in ("B", "KB", "MB", "GB"):
        if b < 1000 or unit == "GB":
            return ("%.1f %s" % (b, unit)) if unit == "GB" and b < 10 else ("%d %s" % (round(b), unit))
        b /= 1024.0


def safe_name(name):
    name = os.path.basename(name.replace("\\", "/")).strip().lstrip(".")
    name = re.sub(r"[\x00-\x1f\x7f/]", "", name)[:180]
    return name or "file"


def settle(part, name):
    """The whole file under the first free name, never over another: two phones both send "image.jpg"."""
    stem, ext = os.path.splitext(name)
    path, n = os.path.join(INTO, name), 1
    while True:
        try:
            os.close(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600))
        except FileExistsError:
            n += 1
            path = os.path.join(INTO, "%s %d%s" % (stem, n, ext))
            continue
        try:
            os.replace(part, path)      # over the empty one just made here, which nobody else can have
        except OSError:
            os.unlink(path)
            raise
        return path


PAGE = """<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Drop</title>
<style>
:root{color-scheme:dark;--ink:#f2efe9;--dim:#a9a49b;--line:#ffffff24;--ground:#0e0d0c;--accent:#ffb86b}
*{box-sizing:border-box}body{margin:0;background:var(--ground);color:var(--ink);font:17px/1.45 system-ui,sans-serif;padding:28px 22px 48px;max-width:640px;margin:auto}
h1{font-size:22px;font-weight:650;letter-spacing:-.01em;margin:0 0 4px}p{color:var(--dim);margin:0 0 26px}
h2{font-size:12px;font-weight:600;letter-spacing:.08em;text-transform:uppercase;color:var(--dim);margin:30px 0 6px}
a.f{display:flex;justify-content:space-between;gap:16px;padding:16px 0;border-top:1px solid var(--line);color:var(--ink);text-decoration:none}
a.f:last-of-type{border-bottom:1px solid var(--line)}a.f span{color:var(--dim);white-space:nowrap;font-variant-numeric:tabular-nums}
a.f b{font-weight:550;overflow-wrap:anywhere}
label{display:block;border:1px solid var(--line);border-radius:14px;padding:22px;text-align:center;color:var(--ink)}
label:active{border-color:var(--accent)}input{display:none}
#log div{padding:12px 0;border-top:1px solid var(--line);display:flex;justify-content:space-between;gap:16px}#log span{color:var(--dim);font-variant-numeric:tabular-nums}
.none{color:var(--dim);padding:14px 0;border-top:1px solid var(--line);border-bottom:1px solid var(--line)}
</style>
<h1>Drop</h1><p>From %(host)s, on this network. This page closes by itself.</p>
<h2>For you</h2>%(files)s
<h2>Send back</h2><label>Choose files to send to %(host)s<input type="file" multiple id="pick"></label><div id="log"></div>
<script>
const log = document.getElementById("log");
document.getElementById("pick").onchange = async e => {
  for (const f of e.target.files) {
    const row = document.createElement("div"), what = document.createElement("b"), how = document.createElement("span");
    what.textContent = f.name; how.textContent = "sending"; row.append(what, how); log.append(row);
    try {
      const r = await fetch("in/" + encodeURIComponent(f.name), { method: "POST", body: f });
      how.textContent = r.ok ? "arrived" : (r.status === 413 ? "too large" : "not taken");
    } catch (x) { how.textContent = "did not arrive"; }
  }
  e.target.value = "";
};
</script></html>"""


class Page(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "Drop"
    sys_version = ""
    timeout = 30        # a phone that went out of reach in the middle does not hold the page open

    def log_message(self, *a):
        pass

    def who(self):
        return self.client_address[0], device(self.headers.get("User-Agent", ""))

    def plain(self, code, words=""):
        body = words.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)
        self.close_connection = True

    def inside(self):
        """The part of the path after the key; None when the key is not there or the time is up."""
        if time.time() >= until:
            return None
        path = urllib.parse.urlsplit(self.path).path
        lead = "/" + KEY + "/"
        return path[len(lead):] if path.startswith(lead) else None

    def do_GET(self):
        global busy
        rest = self.inside()
        if rest is None:
            return self.plain(404)
        ip, dev = self.who()
        files = offer()
        if rest == "":
            rows = "".join('<a class="f" href="f/%d" download><b>%s</b><span>%s</span></a>' % (n, html.escape(name), size_words(size))
                           for n, _, name, size in files) or '<div class="none">Nothing is offered right now.</div>'
            body = (PAGE % {"host": html.escape(os.uname().nodename), "files": rows}).encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            self.end_headers()
            self.wfile.write(body)
            say(event="visit", who=ip, device=dev)
            return
        m = re.fullmatch(r"f/(\d+)", rest)
        found = next((f for f in files if m and f[0] == int(m.group(1))), None)
        if not found:
            return self.plain(404)
        n, path, name, size = found
        try:
            src = open(path, "rb")
        except OSError:
            return self.plain(404)
        busy += 1
        try:
            self.send_response(200)
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("Content-Length", str(size))
            self.send_header("Content-Disposition", "attachment; filename*=UTF-8''" + urllib.parse.quote(name))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            sent, told = 0, 0.0
            with src:
                while sent < size:
                    block = src.read(min(262144, size - sent))
                    if not block:
                        break
                    self.wfile.write(block)
                    sent += len(block)
                    if time.time() - told > 0.2 and sent < size:
                        told = time.time()
                        say(event="taking", who=ip, device=dev, n=n, name=name, sent=sent, size=size)
            if sent == size:
                say(event="taken", who=ip, device=dev, n=n, name=name, size=size)
        except (BrokenPipeError, ConnectionResetError, TimeoutError):
            say(event="left", who=ip, device=dev, n=n, name=name)
            self.close_connection = True
        finally:
            busy -= 1

    def do_POST(self):
        global busy
        rest = self.inside()
        if rest is None or not rest.startswith("in/"):
            return self.plain(404)
        ip, dev = self.who()
        try:
            size = int(self.headers.get("Content-Length", ""))
        except ValueError:
            return self.plain(411)
        if size < 0 or size > MOST or size > shutil.disk_usage(INTO if os.path.isdir(INTO) else os.path.dirname(INTO)).free - 268435456:
            return self.plain(413)
        name = safe_name(urllib.parse.unquote(rest[3:]))
        os.makedirs(INTO, exist_ok=True)
        part = None
        busy += 1
        try:
            got, told = 0, 0.0
            fd, part = tempfile.mkstemp(prefix=".drop-", suffix=".part", dir=INTO)
            with os.fdopen(fd, "wb") as out:
                while got < size:
                    block = self.rfile.read(min(262144, size - got))
                    if not block:
                        break
                    out.write(block)
                    got += len(block)
                    if time.time() - told > 0.2 and got < size:
                        told = time.time()
                        say(event="arriving", who=ip, device=dev, name=name, got=got, size=size)
            if got != size:
                os.unlink(part)
                say(event="left", who=ip, device=dev, name=name)
                self.close_connection = True
                return
            os.chmod(part, 0o666 & ~UMASK)
            path = settle(part, name)
            say(event="arrived", who=ip, device=dev, name=name, saved=os.path.basename(path), size=size, path=path)
            self.plain(200, "arrived")
        except OSError:
            try:
                if part: os.unlink(part)
            except OSError:
                pass
            say(event="left", who=ip, device=dev, name=name)
            self.close_connection = True
            try:
                self.plain(500)
            except OSError:
                pass
        finally:
            busy -= 1


class DropServer(ThreadingHTTPServer):
    def server_bind(self):
        # The page uses the numeric address. Opening it must not wait for reverse DNS.
        TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address[:2]


try:
    server = DropServer((ADDR, PORT), Page)
except OSError as e:
    sys.stderr.write("Drop could not open port %d: %s\n" % (PORT, e.strerror or e))
    sys.exit(1)
PORT = server.server_port  # port 0 asks the system to pick an available port
server.daemon_threads = True
why = ["time"]


def stop(*_):
    why[0] = "stopped"
    threading.Thread(target=server.shutdown, daemon=True).start()


signal.signal(signal.SIGTERM, stop)
signal.signal(signal.SIGINT, stop)


def clock():
    seen = None
    while True:
        time.sleep(0.5)
        try:
            now = os.stat(OFFER).st_mtime
        except OSError:
            now = None
        if now != seen:
            seen = now
            try:
                offer()
            except Exception as e:      # whatever a name does, this thread goes on: it is what closes the page
                sys.stderr.write("Drop could not read what is offered: %s\n" % e)
        # What is still moving may finish; anything new is refused from then on (inside).
        if time.time() >= until and busy == 0:
            server.shutdown()
            return
        # Whoever opened it (the window, or a terminal) is gone: the page goes with it.
        try:
            if WATCH > 1:
                os.kill(WATCH, 0)
        except ProcessLookupError:
            why[0] = "stopped"
            server.shutdown()
            return
        except PermissionError:
            pass


with open(OFFER + ".pid", "w") as f:
    f.write(str(os.getpid()))
say(event="open", url="http://%s:%d/%s/" % (ADDR, PORT, KEY), address=ADDR, port=PORT, until=int(until), into=INTO)
offer()
threading.Thread(target=clock, daemon=True).start()
server.serve_forever()
server.server_close()
say(event="closed", why=why[0])
PY
  local rc=$?
  rm -f "$drop_room/offer" "$drop_room/offer.pid"
  return $rc
}

# Close the Drop that is open. 1 when none is.
drop_stop() {
  local pid
  pid=$(cat "$drop_room/offer.pid" 2>/dev/null) || return 1
  [[ "$pid" =~ ^[0-9]+$ ]] && kill "$pid" 2>/dev/null
}

# Let phones in: with the firewall on and Drop not yet allowed, takumi firewall allow asks (its own question).
# 1 when it stays shut.
drop_shut() {  # true when the firewall is on and Drop is not let in
  local fw
  fw=$(takumi firewall --json 2>/dev/null || true)
  jq -e '(.state == "on" or .state == "restart") and ((.apps // []) | index("Drop") | not)' >/dev/null 2>&1 <<< "$fw"
}
drop_let_in() {
  if drop_shut; then takumi firewall allow Drop || return 1; fi
  return 0
}
# The askpass that shows a password field on the Core's card (commands/approve/askpass, docs/approvals.md):
# the session's, else the checkout's beside this library, else the installed one.
drop_askpass() {
  local c here
  here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd) || here=""
  for c in "${SUDO_ASKPASS:-}" "${here:+$here/commands/approve/askpass}" /usr/lib/takumi/commands/approve/askpass; do
    [[ -n "$c" && -x "$c" ]] && { printf '%s\n' "$c"; return 0; }
  done
  return 1
}
# drop_let_in_from_window: the window has no conversation and no terminal, so the allow runs the way the Core
# runs it (TAKUMI_CORE=1): pressing "Let phones in" is the yes, and sudo -A asks for the password on
# the Core's card through the askpass, never in an argument. Returns 0 let in (or not shut), 1 still shut.
drop_let_in_from_window() {
  drop_shut || return 0
  local askpass
  askpass=$(drop_askpass) || return 1
  printf 'yes\n' | TAKUMI_CORE=1 SUDO_ASKPASS=$askpass takumi firewall allow Drop >/dev/null 2>&1 || return 1
}
