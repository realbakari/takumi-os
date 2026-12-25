# Approvals

When an app or a command needs your password to change the system, the Core
asks for it, in the Lock's field, above everything else. Nothing opens a
terminal or a separate dialog, and the password never travels as an argument.

## Two ways in

- **Apps, through polkit.** The shell is the session's polkit agent
  (`shell/Sources/Approvals.qml`, `PolkitAgent` at `/org/takumi/PolkitAgent`).
  An app that asks polkit (Files opening a disk, the network, the printer,
  fwupd, the power mode) gets the Core, titled by what is being done:
  "Opening a disk needs your password", "Updating firmware needs your
  password". An unknown action says "Your password is needed" with polkit's
  own message under it, cleaned of its jargon.
- **Commands, through `sudo -A`.** The session sets `SUDO_ASKPASS` to
  `takumi approve askpass`. A command that calls `core_sudo "<why>" <command>`
  (`lib/core.sh`) runs `sudo -A` with `TAKUMI_SUDO_WHY` set, and the Core is
  titled with the why: "Updating Takumi needs your password". At a terminal,
  `core_sudo` is plain `sudo`.
- **An AI agent's `sudo`.** When Claude Code, Codex or opencode (or Takumi's
  own MCP server, `takumi mcp serve`, for any agent) is among the processes
  above the `sudo`, the Core says so: "Claude Code asks for your password",
  and under it the why, when there is one, and "To run tee /etc/hosts", the
  `sudo`'s own command with its options dropped, control characters removed,
  cut at 80 characters. askpass reads this from `/proc`: each process's name
  and program, and `TAKUMI_AGENT`, which `takumi agent open` sets for the
  agent it starts, nearest the `sudo` first. At a terminal the prompt says the
  same. It names; it does not guard: an agent you let run `sudo` is still as
  trusted as you made it, and one that hides from the walk is asked as any
  command is.

## The keyring's password

When an app wants a password kept in a keyring that is locked, or makes a new
keyring, gnome-keyring asks through gcr's prompter. Takumi answers on that
prompter's D-Bus name: `default/keyring/prompter.py`, installed as
`/usr/share/takumi/keyring/prompter.py`, with activators for
`org.gnome.keyring.SystemPrompter` and `org.gnome.keyring.PrivatePrompter` in
`/usr/local/share/dbus-1/services`. The bus reads that folder before
`/usr/share`, so gcr-prompter's own window never opens. The protocol is gcr's
([gcr's prompter docs](https://gnome.pages.gitlab.gnome.org/gcr/gcr-3/class.SystemPrompter.html)):
`BeginPrompting`, `PerformPrompt` and `StopPrompting` on
`/org/gnome/keyring/Prompter`, and answers through `PromptReady` to the
asker's callback. The password goes back sealed by gcr's secret exchange
(`sx-aes-1`: a Diffie-Hellman key over RFC 3526's 1536-bit group, HKDF-SHA256,
AES-128-CBC), with `python-cryptography` for the AES.

The Core asks in Takumi's words through the same FIFO as a `sudo`
(`qs ipc call approvals askWith <fifo> <title> <detail> <hint> <failed>
<name>`): "Open your keyring" for the login keyring, "Open a keyring" with the
keyring's name for another, "Choose a password for the new keyring" asked
twice for a new one ("Those were not the same. Choose again" when the two
differ). A wrong password is asked again with the field rung in red. The
name travels apart, so the sentence around it is translated. A question that
needs no password (gcr's confirm) is a yes or no (`approvals confirm <fifo>
<title> <detail> <yes>`), the same pair of buttons as an agent's request.
Esc, or the app giving up, cancels; a quiet **Cancel** under the field does
the same and names the key (**Esc**). A wrong password's reason ("That was not
it. Try again") takes the field's place in the danger ink, beside the
field's red hairline. **Show** and **Hide** sit in the field as a capsule,
like every button inside the Core. A typed password is sent with a strength
above zero, so gnome-keyring never asks "Store passwords unencrypted?" for a
password that is there.

## A key's passphrase: GnuPG and SSH

gpg-agent asks for an OpenPGP key's passphrase (to sign, to decrypt, to make a
key) through a pinentry, over its stdin and stdout in the
[Assuan protocol](https://www.gnupg.org/documentation/manuals/assuan/).
Arch's `/usr/bin/pinentry` reads `/etc/pinentry/preexec` before it picks a
window, and Takumi's (`etc/pinentry/preexec`, installed by the session step)
hands the conversation to `takumi approve pinentry`
(`commands/approve/pinentry`). That speaks pinentry's commands itself and asks
in the Core through the same FIFO as the keyring: "Unlock your OpenPGP key"
with the key's owner as the name, "Choose a passphrase for the new key" typed
twice (gpg-agent hears `PIN_REPEATED`), "Unlock your SSH key" for an SSH key
gpg-agent keeps, a wrong passphrase asked again in red, and a yes or no for
gpg-agent's confirmations. Esc, or a Core that could not be asked, cancels;
an empty passphrase is never sent for one. With no Core running at all (a
text console, before the session), it hands over to `pinentry-curses`, or
`pinentry-tty`, before saying a word, so gpg-agent never notices.

SSH keys are kept by gcr's SSH agent (`gcr-4`; `gcr-ssh-agent.socket`,
enabled for every account by the session step), whose socket sets
`SSH_AUTH_SOCK` for the session. The first time a key with a passphrase is
used, the agent asks for it through gcr's prompter, which is Takumi's (above):
"Unlock your SSH key", with the key's file name. gcr's choice to unlock the
key at every login is not offered; the agent keeps a key it unlocked until you
sign out. A wrong passphrase there ends the attempt (gcr loads the key through
`ssh-add`, which does not ask again); the next use asks again.

## Sharing the screen

An app that wants to share the screen asks xdg-desktop-portal, and Takumi's
second portal backend answers for ScreenCast: `default/portal/core.py`
(`org.freedesktop.impl.portal.desktop.takumi.core`, started by
`takumi-portal.service`; `takumi-core.portal` and `niri-portals.conf` send
ScreenCast there, with GNOME's portal behind it). It asks the Core through the
same FIFO (`qs ipc call approvals share <fifo> <app> <types> <multiple>
<dynamic>`), and the Core shows what the app may see
(`shell/Core/SharePick.qml`): the screens, each as it is now (live, through
wlr-screencopy), then **Choose as you go** (niri's Dynamic Cast Target,
[sharing.md](sharing.md#your-screen-in-a-call)) and the open windows by icon,
title and app, the one you are in first. The screen the Core is on, or the
window you are in, is chosen from the start; arrows move, Enter shares, Esc
cancels, and when the app may have more than one, a click or Space adds one.
The answer, `monitor:<connector>` or `window:<id>`, goes back through the
FIFO; the backend checks it is one the app asked for, then records it through
niri's screencast service (Mutter's `org.gnome.Mutter.ScreenCast`, which niri
speaks), and hands the app its PipeWire streams with their place and size.
Nothing is recorded before you choose. When the app gives up while you choose,
the Core stops asking. The portal's backend interface:
[ScreenCast](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.ScreenCast.html).

## An app asking for the camera or your location

A sandboxed app (a Flatpak, or a browser using the portal) that wants the
camera, your location, to take screenshots, to change the background or to
run in the background asks xdg-desktop-portal, which asks its Access backend.
The same `default/portal/core.py` answers for Access (`niri-portals.conf` sends
it there, with GTK's behind it) and asks the Core through the FIFO (`qs ipc call
approvals access <fifo> <mark> <sentence>`): the portal's own sentence for who
wants what ("Firefox wants to access the camera", already in your language),
a mark for the kind (the camera, a pin for location, the screenshot mark, a
picture for the background, else a shield), and **Don't allow** and **Allow**.
Enter allows, Esc does not. xdg-desktop-portal keeps the answer in its
permission store, so the app is not asked again; the card says where that is
changed ("change it under App permissions in the Palette"): **App permissions**
in the Palette (type "privacy", "permissions", "camera" or "location") lists
every answer kept as it stands ("Firefox may use the camera"), and Enter on one
forgets it ([palette.md](palette.md#settings-by-topic-and-help)). `takumi
privacy` prints the same list (`list` for the Palette, tab-separated), and
`takumi privacy forget <app> [camera|location|screenshots|background|running]`
takes one back, so the app asks again. A request with
choices to pick among goes on to GTK's backend; one the app gives up on stops
the question. The portal's backend interface:
[Access](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.Access.html).
The microphone has no portal question: apps reach it through PipeWire, and the
microphone rows of the Core's sound say who is listening
([sound.md](sound.md)).

## Which app opens it

When a sandboxed app opens a file or a link and xdg-desktop-portal needs you to
choose the app (none set for that kind of file, or the app asked to choose),
it asks its AppChooser backend, the same `default/portal/core.py`
(`niri-portals.conf` sends AppChooser there, with GTK's behind it). The Core
shows **Open “Report.pdf” with** and the apps the portal offers by icon and
name (`shell/Core/AppPick.qml`), the one you chose last time first, marked
**Last used**, and chosen from the start. Up and down move, Enter or a second
click opens, Esc cancels. The app's desktop id goes back through the FIFO
(`qs ipc call approvals choose <fifo> <what> <last> <apps>`), and the backend
gives the app only one it offered, or one added while you chose (an app just
installed). With no app to offer, the card says so and offers only Cancel.
Takumi's own Files has its own **Open with…** ([files.md](files.md)). The
portal's backend interface:
[AppChooser](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.AppChooser.html).

## Screenshots, a colour, a picture for the sky

The same backend answers Screenshot and Wallpaper (`niri-portals.conf`, GNOME's
portal behind them), with Takumi's own tools rather than a dialog of its own:

- An app asking for a screenshot it lets you choose gets `takumi screen shot
  area`: niri draws the selection, Esc takes nothing and cancels. One that does
  not ask you to choose gets the whole screen, as xdg-desktop-portal has
  already asked you, once, whether that app may (the Access card above). The
  picture is saved where every screenshot goes and its address goes back.
- An app asking for a colour from the screen gets niri's colour picker.
- An app asking to put a picture on the sky with a preview shows it in the
  Core: **{app} wants to put this picture on your sky**, the picture as it
  will be cropped, "Only the sky changes; the colours stay", and **Put it on
  the sky**. Yes runs `takumi theme sky <picture>`, which keeps a copy among
  your own skies. Without a preview, it is put on the sky at once.

Remote desktop through the portal needs Mutter's remote desktop service,
which niri does not have; Takumi's remote help is `takumi screen remote`
([capture.md](capture.md)). The portal's backend interfaces:
[Screenshot](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.Screenshot.html),
[Wallpaper](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.Wallpaper.html).

## An agent's request

An AI agent asking Takumi's MCP server for a command that changes something
asks no password: `takumi agent ask` hands the shell a FIFO the same way
(`qs ipc call approvals agentAsk <fifo> <who> <what for> <line> <yes|no>`),
and the Core shows the card in the same place. Its title is who asks and the
act, from the command's summary in its ABOUT block up to its first pause, "on
or off" made the one the line asks for: "Claude Code wants to turn Bluetooth
off" (`shell/Sources/AgentAct.js`, from `takumi --manifest`, read once and
again when an agent asks for a command it does not know yet). Under it, the
command's `undo:` line for those words ([undo.md](undo.md)): **Undo from
Earlier**, or as Ask's card says it, "Goes back in part · Its data stays",
"Undo cannot put it back · Set it again", "Cannot be taken back · The message
is sent". Hands' own questions say it the same way after what they ask. Then the exact line in mono, then **No**, **For this task** and **Until tonight** (only when
the last word is yes: risk 1, a named agent, and not a line that runs a command it was given; at night it reads **Until
morning**) and **Allow once**. Enter allows once, Esc says no. Nothing is
allowed for ever. The answer, `once`, `task`, `tonight` or `no`, goes back through the FIFO by
the same writer as a password; askpass's `gone` takes the card away when the
asking ends. An Enter in the card's first 600 ms (`Style.answerGuard`) is not a
yes: you may have been typing. While your work is open (`Super+O`) the card
stands beside that agent's own windows instead
([the-strip.md](the-strip.md#your-work)): `approvals agentFrom <fifo> <session>`,
called first, says whose it is. When that cannot be told, or its workspace is
out of sight, it stays in the Core. See [development.md](development.md#agents-watched).

## Hands' question

Before anything that cannot be taken back, Hands asks
([hands.md](hands.md)). The engine writes `ask.json` in
`$XDG_RUNTIME_DIR/takumi/hands/` (its id, question, detail, its own words for
yes and no, and a countdown); `shell/Hands/HandsState.qml` watches it. It takes
its turn among the questions here (`Approvals.kind` "hands"), but it is shown and
answered on Hands' own row in the Core (`shell/Core/HandsFace.qml`), beside the
line that marks the very button it is about. A press on the row gives it the
keyboard: Enter is the answer the ring is on, which begins on the way out for
what cannot be taken back, and Esc is no. An Enter in the first 600 ms may
have been meant for the app and is nothing. With a countdown the row says the
seconds left; Hands itself goes on when its time is up. The answer is one line,
`<id> yes`, `<id> no` or the number of an option, written whole to `answer` and
renamed into place; the question goes at once, and for good when the engine
takes `ask.json` away.

## The answer's path

`takumi approve askpass` makes a FIFO only you can open (`mkfifo -m 600` in
`$XDG_RUNTIME_DIR`), hands its path and the why to the shell over IPC
(`qs ipc call approvals ask <fifo> <why>`, or `askFrom <fifo> <why> <agent>
<command>` for an agent; a shell from before `askFrom` is asked the old way),
and waits on it. The shell writes
the answer into the FIFO through `dd`'s standard input, never as an
argument, so no other process sees it in `ps`, and nothing logs it. It
writes only into a FIFO that is there (`conv=nocreat`), so an answer for an
askpass that has gone never lands in a file, and it gives up after five
seconds on a FIFO nobody reads (askpass killed outright); an answer given
meanwhile waits its turn. However askpass ends without an answer (Ctrl-C on
the `sudo`, the terminal closed), it removes the FIFO and tells the shell
(`qs ipc call approvals gone <fifo>`), and the Core stops asking. Enter
sends it; Esc sends an empty line, which makes `sudo` give up. A second ask
within twenty seconds means the first password was wrong: the field shakes and
starts empty. With no shell answering, `takumi approve askpass` asks at the terminal
when there is one, and otherwise fails, so `sudo` fails rather than hangs.

## Checked by

`test/screencast` checks the backend is installed and chosen for ScreenCast,
reads the Core's answers as the portal allows them, and on a bus of its own
makes the whole request as xdg-desktop-portal does, against stand-ins for the
Core and for niri's screencast service: a screen, a window, Choose as you go
and two at once recorded and handed back with their streams; cancelled,
refused (an answer the app did not ask for) and given up while asked, with
nothing recorded. For Access it checks the Core is asked with the portal's sentence and
the right mark, a yes grants and anything else refuses, choices go on to a
stand-in for GTK's backend with its answer back to the app, and an app giving
up cancels. For AppChooser it checks the Core is given the file's name, the last
app first and only ids it can pass on, the app chosen goes back, one not offered
is refused, one added while you chose is taken, and cancelling and giving up
both cancel. Against stand-ins for takumi and niri it checks a screenshot to
choose (an area) and one not to (the screen), Esc, a colour and none, and a
picture for the sky asked with its preview, refused, put without a question,
not a file here, and given up. `test/privacy` reads and takes back answers in a fake permission
store.

`test/pinentry` holds whole Assuan conversations as gpg-agent does, against a
stand-in for the Core: a key unlocked in Takumi's words with its owner named,
the passphrase sent back escaped and never handed to the Core's arguments,
Esc and a Core that could not be asked both cancelling, a wrong passphrase, a
new one typed twice and again when the two differ, a yes and a no, SSH keys,
no FIFO left, and no Core at all handing over to the terminal's pinentry. On
the VM it was also run under a real gpg-agent through Arch's own
`/usr/bin/pinentry` and the preexec (a key made, a wrong passphrase, a good
signature, Esc), and gcr's SSH agent unlocked a key through the prompter.

`test/keyring` checks the prompter is installed before gcr-prompter's own and
the Core takes its two kinds of question; the words for each keyring request;
the secret exchange read back by gcr's own C library (`libgcr-base-3`
through ctypes) for a plain, an accented and a long secret; and, where
gnome-keyring is, the whole conversation on a bus of its own, with a stand-in
for the Core: a new keyring made, locked, a wrong password asked again and
the right one opening it, never asking "Store passwords unencrypted?".

`test/approvals` runs `takumi approve askpass` against a fake shell: the answer comes
back on standard output, Esc refuses, the why reaches the Core, the FIFO is
private and gone afterwards, an askpass stopped before the answer tells the
Core to stop asking, the shell's own writer leaves no file holding an answer
for a FIFO that is gone, and with no shell and no terminal it fails instead
of waiting. Against a fake `/proc` (`TAKUMI_PROC`, the `sudo`'s pid in
`TAKUMI_ASKPASS_FROM`) it names Claude Code by its process name, Codex by
its program under node, the agent `TAKUMI_AGENT` names before either, "An AI
agent" under Takumi's MCP server, nobody under a plain shell, and the command
cleaned and cut; a shell without `askFrom` still gets asked.
