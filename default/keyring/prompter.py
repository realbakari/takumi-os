#!/usr/bin/env python3
# The keyring's password requests, asked in the Core. gnome-keyring asks for a password (to open a keyring, to
# choose one for a new keyring) through whoever owns org.gnome.keyring.SystemPrompter on the session bus; GNOME's
# own window is gcr-prompter. This owns that name instead and draws each request in the Core: a password, a new
# password typed twice, or a yes/no. It speaks gnome-keyring's prompter protocol itself (gcr's
# org.gnome.keyring.internal.Prompter, as gcr/gcr-system-prompter.c does), and gcr's secret exchange
# (gcr/gcr-secret-exchange.c, "sx-aes-1"), so the password crosses the bus only encrypted. gcr's own
# GcrSecretExchange is not used: through PyGObject its send() hands gcr the wrong bytes. In the session it
# asks through the same private FIFO as takumi approve askpass: never as an argument, never on disk.
# TAKUMI_PROMPT_ASK names another asker (the tests). gcr: https://gnome.pages.gitlab.gnome.org/gcr/gcr-3/
import base64, hashlib, hmac, os, re, secrets, subprocess, sys, tempfile, threading

from gi.repository import Gio, GLib

PATH = "/org/gnome/keyring/Prompter"
IFACE = "org.gnome.keyring.internal.Prompter"
CALLBACK = "org.gnome.keyring.internal.Prompter.Callback"
XML = """<node><interface name="org.gnome.keyring.internal.Prompter">
  <method name="BeginPrompting"><arg name="callback" type="o" direction="in"/></method>
  <method name="PerformPrompt"><arg name="callback" type="o" direction="in"/><arg name="type" type="s" direction="in"/>
    <arg name="properties" type="a{sv}" direction="in"/><arg name="exchange" type="s" direction="in"/></method>
  <method name="StopPrompting"><arg name="callback" type="o" direction="in"/></method>
</interface></node>"""
ASK = os.environ.get("TAKUMI_PROMPT_ASK") or ""


def plain(s):
    return " ".join(str(s or "").replace("“", "").replace("”", "").replace("_", "").split())


def words(props, kind):
    """Title, detail and the keyring's name, in Takumi's words for what gnome-keyring asks; gcr's own words
    for anything else. The Core translates the sentence and puts the name in it ({name})."""
    title, message, desc = plain(props.get("title")), plain(props.get("message")), plain(props.get("description"))
    low = " ".join((title, message, desc)).lower()
    m = re.search(r"keyring (?:called )?(.+?)(?:[,.]|$)", desc)
    name = m.group(1).strip() if m else ""
    if kind == "password" and props.get("password-new"):
        if "new keyring" in low:
            return ("Choose a password for the new keyring",
                    "An app is making a keyring called {name}. This password opens it" if name else desc, name)
        return ("Choose a new password for the keyring", desc or message, "")
    if kind == "password" and "keyring" in low and ("locked" in low or "unlock" in low):
        if name == "login" or (not name and "login" in low):
            return ("Open your keyring", "An app wants a password it keeps there. Your keyring opens with your password", "")
        return ("Open a keyring", "An app wants a password kept in the keyring {name}" if name else desc or message, name)
    if kind == "password" and "private key" in low:   # gcr's SSH agent, for a key with a passphrase
        # gcr's agent loads the key through ssh-add, whose own prompt it quotes: "Enter passphrase for <path>:".
        m = re.search(r"private key [“\"](.+?)[”\"]", str(props.get("description") or ""))
        key = m.group(1).strip() if m else ""
        key = os.path.basename(re.sub(r"^Enter passphrase for (key )?|:$", "", key).strip().strip("'"))
        return ("Unlock your SSH key", "An app wants to use the key {name}" if key else "An app wants to use it", key)
    return (message or title or "A password is needed", desc if desc != (message or title) else "", "")


# RFC 3526's 1536-bit MODP group ("ietf-ike-grp-modp-1536" in gcr's egg/egg-dh.c), generator 2.
PRIME = int(
    "FFFFFFFFFFFFFFFFC90FDAA22168C234C4C6628B80DC1CD129024E088A67CC74020BBEA63B139B22514A08798E3404DD"
    "EF9519B3CD3A431B302B0A6DF25F14374FE1356D6D51C245E485B576625E7EC6F44C42E9A637ED6B0BFF5CB6F406B7ED"
    "EE386BFB5A899FA5AE9F24117C4B1FE649286651ECE45B3DC2007CB8A163BF0598DA48361C55D39A69163FA8FD24CF5F"
    "83655D23DCA3AD961C62F356208552BB9ED529077096966D670C354E4ABC9804F1746C08CA237327FFFFFFFFFFFFFFFF", 16)
SECTION = "[sx-aes-1]"


def unsigned(n):
    """An integer as gcr writes one: big-endian, no leading zero bytes."""
    return n.to_bytes(max(1, (n.bit_length() + 7) // 8), "big")


class Exchange:
    """gcr's secret exchange, the side that sends the secret: Diffie-Hellman over the group above, HKDF-SHA256
    (salt of zeros, no info) to a 16-byte key, AES-128-CBC with PKCS#7 padding and a fresh 16-byte IV, each
    value in base64 in a key file under [sx-aes-1]."""

    def __init__(self):
        bits = PRIME.bit_length()
        self.priv = (secrets.randbits(bits - 1) | 1)
        self.public = unsigned(pow(2, self.priv, PRIME))
        self.key = None

    @staticmethod
    def fields(text):
        out, inside = {}, False
        for line in str(text or "").splitlines():
            line = line.strip()
            if line.startswith("["):
                inside = line == SECTION
            elif inside and "=" in line:
                k, v = line.split("=", 1)
                out[k.strip()] = v.strip()
        return out

    def begin(self):
        return "%s\npublic=%s\n" % (SECTION, base64.b64encode(self.public).decode())

    def receive(self, text):
        f = self.fields(text)
        if self.key is None:
            try:
                peer = int.from_bytes(base64.b64decode(f["public"], validate=True), "big")
            except (KeyError, ValueError):
                return False
            if not 1 < peer < PRIME - 1:
                return False
            ikm = unsigned(pow(peer, self.priv, PRIME))
            prk = hmac.new(bytes(32), ikm, hashlib.sha256).digest()          # HKDF extract, salt of zeros
            self.key = hmac.new(prk, b"\x01", hashlib.sha256).digest()[:16]  # HKDF expand, one block, no info
        return True

    def send(self, secret):
        out = "%s\npublic=%s\n" % (SECTION, base64.b64encode(self.public).decode())
        if secret is not None and self.key is not None:
            from cryptography.hazmat.primitives import padding
            from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
            iv = os.urandom(16)
            padder = padding.PKCS7(128).padder()
            padded = padder.update(secret.encode("utf-8")) + padder.finalize()
            enc = Cipher(algorithms.AES(self.key), modes.CBC(iv)).encryptor()
            sealed = enc.update(padded) + enc.finalize()
            out += "secret=%s\niv=%s\n" % (base64.b64encode(sealed).decode(), base64.b64encode(iv).decode())
        return out


class Asking:
    """One question in the Core, answered through a FIFO; stop() ends it from outside (the app gave up)."""

    def __init__(self):
        d = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
        self.fifo = os.path.join(d, "takumi-keyring.%d.%d" % (os.getpid(), id(self)))
        self.stopped = False

    def run(self, kind, title, detail, hint, failed, name=""):
        """failed: "no", "yes" (that was not it) or the sentence to show in its place."""
        try:
            os.unlink(self.fifo)
        except FileNotFoundError:
            pass
        os.mkfifo(self.fifo, 0o600)
        try:
            if ASK:
                cmd = [ASK, kind, self.fifo, title, detail, hint, failed, name]
            elif kind == "confirm":
                cmd = ["qs", "-c", "takumi", "ipc", "--any-display", "call", "approvals", "confirm", self.fifo, title, detail, hint]
            else:
                cmd = ["qs", "-c", "takumi", "ipc", "--any-display", "call", "approvals", "askWith", self.fifo, title,
                       detail, hint, failed, name]
            if self.stopped or subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode != 0:
                return None
            with open(self.fifo) as f:
                line = f.readline()
            line = line[:-1] if line.endswith("\n") else line
            return None if self.stopped or line == "" else line
        finally:
            try:
                os.unlink(self.fifo)
            except FileNotFoundError:
                pass

    def stop(self):
        self.stopped = True
        if not ASK:
            subprocess.run(["qs", "-c", "takumi", "ipc", "--any-display", "call", "approvals", "gone", self.fifo],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:  # the reader is waiting on the FIFO: an empty line lets it go
            fd = os.open(self.fifo, os.O_WRONLY | os.O_NONBLOCK)
            os.write(fd, b"\n")
            os.close(fd)
        except OSError:
            pass


class Prompt:
    def __init__(self, caller, path):
        self.caller, self.path = caller, path
        self.exchange = Exchange()
        self.received = False
        self.ready = False
        self.new = False        # the request being answered asks for a new password
        self.asking = None
        self.watch = 0


class Prompter:
    def __init__(self, bus, single):
        self.bus, self.single = bus, single
        self.prompts = {}       # (caller, path) -> Prompt
        self.waiting = []       # keys, in order
        self.active = set()

    def call(self, conn, sender, path, iface, method, params, inv):
        key = (sender, params.unpack()[0])
        if method == "BeginPrompting":
            if key in self.prompts:
                inv.return_dbus_error("org.freedesktop.DBus.Error.Failed", "Already begun prompting for this prompt callback")
                return
            p = Prompt(*key)
            p.watch = Gio.bus_watch_name_on_connection(self.bus, sender, Gio.BusNameWatcherFlags.NONE, None,
                                                       lambda c, n: self.vanished(n))
            self.prompts[key] = p
            inv.return_value(None)
            self.waiting.append(key)
            self.next()
        elif method == "PerformPrompt":
            _, kind, props, received = params.unpack()
            p = self.prompts.get(key)
            if p is None or key not in self.active:
                inv.return_dbus_error("org.freedesktop.DBus.Error.Failed", "Not begun prompting for this prompt callback")
                return
            if not p.ready:
                inv.return_dbus_error("org.freedesktop.DBus.Error.Failed", "Already performing a prompt for this prompt callback")
                return
            if kind not in ("password", "confirm"):
                inv.return_dbus_error("org.freedesktop.DBus.Error.InvalidArgs", "Invalid type argument")
                return
            if not p.exchange.receive(received):
                inv.return_dbus_error("org.freedesktop.DBus.Error.InvalidArgs", "Invalid secret exchange received")
                return
            p.received, p.ready = True, False
            p.new = kind == "password" and bool(props.get("password-new"))
            inv.return_value(None)
            self.ask(p, kind, props)
        elif method == "StopPrompting":
            inv.return_value(None)
            self.stop(key, done=True)

    def next(self):
        if self.single and self.active:
            return
        while self.waiting:
            key = self.waiting.pop(0)
            if key in self.prompts:
                self.active.add(key)
                self.ready(self.prompts[key], "", None)
                if self.single:
                    return

    def ask(self, p, kind, props):
        title, detail, name = words(props, kind)
        failed = "yes" if plain(props.get("warning")) else "no"
        p.asking = asking = Asking()

        def work():
            if kind == "confirm":
                yes = plain(props.get("continue-label")) or "Continue"
                return ("yes" if asking.run("confirm", title, detail, yes, "no") == "yes" else "no", None)
            if not props.get("password-new"):
                hint = "Your passphrase" if title == "Unlock your SSH key" else "Your password"
                pw = asking.run("password", title, detail, hint, failed, name)
                return ("yes", pw) if pw is not None else ("no", None)
            wrong = failed
            while not asking.stopped:
                first = asking.run("password", title, detail, "A new password", wrong, name)
                if first is None:
                    break
                again = asking.run("password", title, "Type the same password again", "The same again", "no")
                if again is None:
                    break
                if again == first:
                    return ("yes", first)
                wrong = "Those were not the same. Choose again"
            return ("no", None)

        def go():
            reply, secret = work()
            GLib.idle_add(lambda: (self.answered(p, asking, reply, secret), False)[1])
        threading.Thread(target=go, daemon=True).start()

    def answered(self, p, asking, reply, secret):
        if p.asking is not asking or (p.caller, p.path) not in self.prompts:
            return  # stopped while asking
        p.asking = None
        self.ready(p, reply, secret)

    def ready(self, p, reply, secret):
        sent = p.exchange.send(secret) if p.received else p.exchange.begin()
        # gnome-keyring reads a new password's strength, which GNOME's window reports as you type, and takes 0 for
        # a blank password ("Store passwords unencrypted?"). 1 for any password typed: it judges nothing more.
        # Each value goes wrapped twice, a variant in the variant, as gcr's own prompter sends them
        # (g_variant_new_variant inside "{sv}"); gcr's side unwraps twice and reads one wrap as nothing.
        props = {"password-strength": GLib.Variant("v", GLib.Variant("i", 1 if secret else 0))} if p.new else {}
        if os.environ.get("TAKUMI_PROMPT_DEBUG"):  # what was sent, never the secret itself
            print("reply %r, secret of %s, exchange fields %s" % (reply, None if secret is None else len(secret),
                  list(Exchange.fields(sent))), file=sys.stderr, flush=True)

        def done(conn, res):
            try:
                conn.call_finish(res)
                p.ready = True
            except GLib.Error:
                self.stop((p.caller, p.path), done=False)
        self.bus.call(p.caller, p.path, CALLBACK, "PromptReady",
                      GLib.Variant("(sa{sv}s)", (reply, props, sent)), GLib.VariantType("()"),
                      Gio.DBusCallFlags.NO_AUTO_START, -1, None, done)

    def stop(self, key, done):
        p = self.prompts.pop(key, None)
        if p is None:
            return
        if key in self.waiting:
            self.waiting.remove(key)
        self.active.discard(key)
        if p.asking is not None:
            p.asking.stop()
            p.asking = None
        if p.watch:
            Gio.bus_unwatch_name(p.watch)
        if done:
            self.bus.call(p.caller, p.path, CALLBACK, "PromptDone", None, GLib.VariantType("()"),
                          Gio.DBusCallFlags.NO_AUTO_START, -1, None, None)
        self.next()

    def idle(self):
        """Nothing asked for a while: the bus starts the prompter again when gnome-keyring next asks."""
        return not self.prompts

    def vanished(self, name):
        for key in [k for k in self.prompts if k[0] == name]:
            self.stop(key, done=False)


def main():
    name = sys.argv[1] if len(sys.argv) > 1 else "org.gnome.keyring.SystemPrompter"
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    prompter = Prompter(bus, single=not name.endswith("PrivatePrompter"))
    info = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]
    bus.register_object(PATH, info, prompter.call, None, None)
    loop = GLib.MainLoop()
    Gio.bus_own_name_on_connection(bus, name, Gio.BusNameOwnerFlags.NONE, None, lambda *a: loop.quit())
    quiet = [0]

    def tick():
        quiet[0] = quiet[0] + 1 if prompter.idle() else 0
        if quiet[0] >= int(os.environ.get("TAKUMI_PROMPT_IDLE", "60")):
            loop.quit()
            return False
        return True
    GLib.timeout_add_seconds(1, tick)
    loop.run()


if __name__ == "__main__":
    main()
