# Hands

Hands is the assistant working the computer with you, live. Say or type what
you want; it looks at the screen and does it in front of you, in any app,
while you keep talking, correct it or take over. It can also draw on the
screen to show you something: a label, a circle round the button to press, a
short list it ticks off as it goes.

It is Takumi's own: it acts through Takumi's commands first, through the
names apps give their buttons and fields second, and with the pointer and
keys last, so most of what it does is exact rather than a guess at pixels.
Every act it takes is written down in Earlier with where it came from, an
Undo where one exists, and nothing it saw or heard is kept.

## Starting and stopping

| Way | Does |
|---|---|
| `Super+Alt+Space` | starts Hands; pressed again, stops it (the key for stopping it when the Core does not hold the keyboard) |
| "Lend a hand" in the Palette | starts it |
| the stop mark in the Core | stops it at once |
| `Esc` twice, quickly | stops it at once; one `Esc` still reaches the app |
| moving the pointer or pressing a key yourself | pauses it while it is working: you have the computer until you say go on ("go on", anything new you tell it, or "Hands, go on" in the Palette); what you do in the Core itself, and anything while it listens or waits on you, does not count |
| `takumi hands stop` | stops it |

While Hands is on, the Core says so just inside the privacy mark, which
stays outermost, and in the same way ("Hands · listening", "Hands · Drafting the email", "Hands ·
paused, you have it"), with the stop mark beside it. Holding `Super+Space`
talks to Hands instead of the assistant; letting go sends what you said.
"Talk freely" in the Palette (`takumi hands listen free`) keeps listening
without a key while Hands is on, the microphone's privacy mark showing all
the while, and Hands ignores what is clearly said to someone else in the room.

The shortcut opens the session panel, or the account choices on first use.
Click the Hands indicator to reopen the panel, even over a full-screen
app. The panel shows the provider and current activity. Type a correction
and press Enter, tap the microphone to speak, or use Stop to end the session.
Escape closes the field. A draft is discarded when the session ends.

Typing in the Palette also works. While Hands is on, type “hands” to open
the panel or “stop” to end the session. Other requests appear as “Tell Hands”.
Voice and text are addressed to the session you started them in. If the
session changes while speech is being transcribed, the result is discarded.

## What it shows you

Hands draws on a layer above every window that never takes a press or a key
([shell/Hands/Overlay.qml](../shell/Hands/Overlay.qml)):

- **words**: a short reply, beside the Core (below it when the Core is at the top, above when at the bottom) or where it is working, in the
  theme's ink on a quiet ground; ask for another colour or size and it changes
  them;
- **a label** above a place on the screen ("Luke 0");
- **a ring** round what to press, and **an arrow** from one place to another;
- **a list** of steps or ideas, each ticked as it is done;
- **a sketch**: lines and boxes it draws to show an idea ("draw the winning
  move", "show me how this could look"), simple strokes in the accent or ink;
- **its pointer**: a second pointer, in the accent, that travels to where it
  will press at the speed you chose, so you can follow it.

**Show me, or do it.** Ask Hands to teach you ("show me how to add a layer
mask") and it rings where to press and says why. After trying it, choose
Next step in the panel or say “go on”. A question or correction also works.

Drawings stay until Hands moves on, is asked to clear them, or stops. With
Reduce Motion its pointer jumps instead of travelling.

## What it will not do without you

- **Anything that cannot be taken back** (sending a message, posting,
  paying, buying, deleting for good, submitting a form) waits on you: Hands
  stops with its pointer on the button and the Core asks "Send the email? ·
  Enter sends now · Esc stops". It waits for your yes for as long as that takes,
  and with no answer nothing is sent. If you would rather it went on by itself,
  `takumi hands confirm countdown` gives you three seconds to stop it (kept by the
  engine; the Core only shows them). Only you can choose that: a model that asks
  for it needs your yes. A sent message says it cannot be unsent.
- **A yes covers that one act.** Hands keeps what you said yes to: the button (its id, role and name), or the
  window and the point, the keys, or a hash of the text. Just before it acts it checks that what is about to run
  is still that; if the screen turned it into something else (the button under the pointer now reads Delete), it
  asks you again about what is there now. A yes is never used for a later act, even the same one again.
- **It never ends your session.** Logging out, shutting down, restarting, sleeping, hibernating and locking are
  yours: Hands refuses them at once, asks nothing, and says "Hands does not end your session; do that yourself."
  That covers Takumi's lock and quit keys (`Super+L`, `Super+Shift+Ctrl+Q`), `Ctrl+Alt+Delete`, the power and
  sleep keys, any key your own niri config binds to `quit` or to a lock, sleep or power-off line, buttons named
  "Shut Down…" or "Lock Screen" anywhere and "Log Out", "Restart" or "Sleep" in the system's own windows, the
  same in a menu, a typed or filled line such as `systemctl poweroff`, and the commands `takumi power off`,
  `restart`, `logout`, `sleep`, `hibernate now` and `takumi lock`.
- **Takumi commands** keep their risk: risk 0 runs, risk 1 and 2 ask in the
  Core exactly as the assistant does ([intent.md](intent.md)).
- **Passwords, card numbers and codes** it never types: it stops and asks you
  to type them, and takes no picture of the screen and reads nothing on it
  until you say you are done.
- It does not run while the screen is locked, and stops when it locks.

## Where it acts, in order

1. **Takumi's commands**, the same tools as the assistant (`switch_bluetooth`,
   `theme_set`, …): instant, exact, with their own Undo.
2. **The app's own names** for its parts, read through the accessibility
   tree (AT-SPI): "press Send", "type into Subject", "choose Garamond". Most
   GTK, Qt, Firefox and Chromium windows name everything.
3. **The pointer and keys**, from what it sees: its pointer moves and presses
   through niri's virtual pointer
   ([wlr-virtual-pointer](https://wayland.app/protocols/wlr-virtual-pointer-unstable-v1)),
   keys go through `wtype`.

The pointer needs `python-pywayland` and `wlr-protocols`; pywayland's scanner
makes the protocol into Python once, in `~/.cache/takumi/hands/`. Without them
Hands says so and works by names and keys alone.

Chromium and Electron apps name their parts only when the accessibility bus
says it is on (`org.a11y.Status IsEnabled`), and read that once, when they
start. `takumi hands start` turns it on and leaves it on; the first time it
says that apps already open show Hands their parts once reopened.

It looks again after every act: a screenshot of the screen it works on,
scaled to at most 1280 pixels wide, with the focused window's named parts and
the list of windows from niri. The parts are read fresh from each app, never
from a copy kept by the accessibility library.

**It checks again just before each act**, without a new screenshot:

- a part to press, fill or choose must still be the same one, showing and
  enabled, with the same role and name, where it was or moved only a little
  (then Hands presses its new centre);
- a press or drag at a point from the screenshot needs the same window under
  that point and the same window in front, at the same place, as niri listed
  them in the look;
- keys and typed text go only to the window that was in front when they were
  planned. Hands sends them in batches (eight keys, 32 characters) and checks
  before each one; if another window came in front, the rest is not sent.

When something changed it does nothing and looks again. A part to press that
is cut off at the edge of a scrolled list is scrolled into view first, by the
app's own toolkit where it can (GTK 4, Qt, Firefox, Chromium) or by giving it
the focus (GTK 3), and pressed where it then is.

## The engine

Type **Hands** in the Palette to pick a provider. If you already use Claude
Code or Codex, choose that account. You can also type `hands claude` or
`hands codex` to open the client for installation or sign-in. Choose it
again after signing in. From a terminal, use `takumi hands setup claude` or
`takumi hands setup codex`. No separate API key is needed for these accounts.

Setup and start check [Claude Code sign-in](https://code.claude.com/docs/en/cli-reference)
with `claude auth status` or [Codex sign-in](https://developers.openai.com/codex/cli/reference/)
with `codex login status`. Hands discards the account details. A failed or
cancelled setup leaves the previous choice in place. Stop Hands to change
providers. Choosing one here leaves Ask unchanged.

| Engine | Uses |
|---|---|
| `claude` | Claude Code's signed-in client and its default model |
| `codex` | Codex's signed-in client and its default model |
| `anthropic` | Claude's computer-use tool on the Messages API, with Takumi's tools beside it, found by [tool search](intent.md) |
| `openai` | OpenAI's computer-use tool on the Responses API, with Takumi's tools beside it |

With no separate choice, Hands follows Ask for Claude Code, Anthropic or
OpenAI. A local Ask model does not select a remote account. While Hands
works, screen images, window information, instructions and action results
go to the chosen provider. The first start with a different provider says
where the images go. The client proposes actions and Takumi checks and
carries them out under the same confirmation rules as the API engines.
If you redirect Hands while a client is planning, Hands ends that client
process group and takes a fresh look before planning the next step. Stopping
Hands or locking the desktop also ends the pending client request.

`~/.config/takumi/hands.toml`:

```toml
engine = ""          # empty follows Ask when supported, or claude, codex, anthropic, openai
model = ""           # direct APIs only, empty for claude-opus-5-5 or gpt-6.2-sol
speed = "normal"     # its pointer: slow, normal or fast
pace = "default"     # default: the model above, medium effort; fastest: claude-haiku-5-5 or gpt-6.1-terra, low effort
confirm = "always"   # always: waits for your yes; countdown: three seconds, then goes on
listen = "held"      # held: while Super+Space is held; free: all the while Hands is on
words = "ink"        # the colour of its words: ink, accent or a theme colour name
```

A running Hands keeps its model and pace until it starts again.

## The commands

| Command | Does |
|---|---|
| `takumi hands` | starts Hands, or stops it when it is on |
| `takumi hands start [--panel]` / `stop` | starts or stops it. The shortcut and Palette pass `--panel` to open the input field. |
| `takumi hands tell <words>` | starts Hands if needed for typed instructions. Use `--session <id>` to require a specific live session, `--from typed\|voice-held\|voice-free` to name the source and `--` before literal instructions. A late speech result cannot restart Hands. |
| `takumi hands go` | goes on after a pause (any instruction also ends a pause) |
| `takumi hands status` | what it is doing, as one line. `--json` gives `on, mode, step, engine, provider, session, teaching, since, ready, why, speed, confirm, pace, listen, listening` |
| `takumi hands speed slow\|normal\|fast` | how fast its pointer travels |
| `takumi hands pace default\|fastest` | the model's pace: the engine's best model, or its quickest |
| `takumi hands confirm always\|countdown` | before what cannot be taken back: wait for your yes (as it starts out), or three seconds and go on |
| `takumi hands listen free\|held` | listen all the while Hands is on, or only while `Super+Space` is held |
| `takumi hands setup [claude\|codex\|anthropic\|openai]` | select a client or key for Hands alone. With no argument it asks. |
| `takumi hands escape` | (hidden) what `Esc` runs while Hands is on: one press is given back to the app (`wtype -k Escape`), a second within 600 ms stops Hands, counted from when the keys were pressed, however busy the computer is; a call within 150 ms of its own give-back is an echo, neither given back nor counted |

## How it works

`takumi hands start` runs the engine, `lib/hands/engine.py`, in the
background. It and the shell talk through `$XDG_RUNTIME_DIR/takumi/hands/`:

| File | Written by | Holds |
|---|---|---|
| `pid` | engine | the engine's process |
| `state.json` | engine | `{"on", "mode": "listening\|working\|paused\|waiting\|stopping", "step": "<words>", "engine", "session", "teaching", "since"}` |
| `draw.json` | engine | what the overlay shows: `{"rev", "items": [...]}` (below) |
| `inbox` | `takumi hands tell`, the Core | one instruction a line, appended: `<typed\|voice-held\|voice-free><tab><words>`; a bare line is typed |
| `ask.json` / `answer` | engine / the Core | a question waiting on you (`{"id", "kind": "irreversible\|risk\|secret\|engine", "question", "detail", "countdown", "yes", "no"}`, with `undo`, how it goes back (`back`, `part`, `hand`, `never`, `nothing`), and `stays`, what does not ([undo.md](undo.md)), and `risk`, `sudo` on Takumi commands) and your answer, `<id> yes` or `<id> no` |
| `listen.pid` | `takumi hands start` | the loop that listens freely, while `listen = "free"` |
| `escape-sent` | `takumi hands escape` | when it last gave an Esc back, so its echo is not counted |
| `own` | the engine's hands | a line for each act Hands injects, so its own input is not taken for yours |
| `touched` | the Core | a line each time you moved the pointer or pressed a key yourself |

While Hands is on, `~/.config/niri/takumi/hands.kdl` (included from
`defaults.kdl`, optional) holds `binds { Escape repeat=false { spawn "takumi"
"hands" "escape"; } }`, so `Esc` reaches Hands first; every way the engine
ends (stop, idle, lock, a crash) empties it to `// Hands is off`. In niri
26.04 keys typed by `wtype` do not pass through niri's binds, so the Esc given
back goes straight to the app.

`draw.json` items, in logical pixels of the output named (parts and windows
the engine reads are in the global layout's pixels, and the model works in the
screenshot's; the engine turns one into the other):

```json
{"id": "a", "kind": "words",  "output": "eDP-1", "x": 0, "y": 0, "text": "Yes, I can hear you", "color": "ink", "size": 18}
{"id": "b", "kind": "label",  "output": "eDP-1", "x": 420, "y": 160, "text": "Luke 0"}
{"id": "c", "kind": "ring",   "output": "eDP-1", "x": 900, "y": 640, "r": 28}
{"id": "d", "kind": "arrow",  "output": "eDP-1", "x": 300, "y": 300, "x2": 520, "y2": 410}
{"id": "e", "kind": "list",   "output": "eDP-1", "x": 1100, "y": 120, "title": "Swiss railway", "rows": [{"text": "Bold bars, not numerals", "done": true}]}
{"id": "f", "kind": "sketch", "output": "eDP-1", "strokes": [[[100, 100], [180, 140], [260, 100]]], "boxes": [{"x": 300, "y": 80, "w": 120, "h": 90}], "color": "accent"}
{"id": "p", "kind": "pointer","output": "eDP-1", "x": 640, "y": 360, "pressing": false}
```

A named control gets an outline sized to its own bounds (`rx` and `ry`
are the horizontal and vertical half sizes). When the compositor omits the
position of a single tiled window, Hands uses Takumi's centered column,
the gap setting and the edge reserved for the Core. This estimate is for
guidance only. It cannot trigger a fallback click if accessibility fails.
If several tiles have no position, Hands still addresses controls by name
and uses screenshot coordinates for guidance instead of treating the
window's corner as the screen's corner.

A `words` item at the origin sits beside the Core. During teaching the
explanation sits beside the target ring where there is room. The overlay
steps aside for the Core's input and approval surfaces.

**Teaching.** Asked to show rather than do, the model calls `teach`: the
engine publishes the ring (id `t`) and its explanation together, presses nothing, and
waits in mode `waiting` with `teaching` set for Next step, a new instruction
or a reported press (a `touched` line marked `press`, then 0.8 s of quiet).
The Core's idle monitor cannot distinguish a click from pointer motion.
On the desktop, use Next step or say “go on” after trying the step.
An idle wake alone never confirms a step. If a plan combines teaching
with other actions, Hands shows only the first teaching step and supporting
annotations. It skips input, app commands and additional steps anywhere in
that plan. The explanation and ring clear together before the next screen
check.

**The loop.** Instructions arrive from the inbox while the engine works; each
round it sends the engine the conversation so far, any new instruction, and
what it now sees, and gets back acts: a Takumi tool, a named part to press or
fill, a pointer or key act, a drawing, a question, or words. An act whose
target's name or the app's own wording reads as sending, posting, paying,
buying, deleting or submitting is held for the question above even when the
model did not ask. A new instruction while an act runs is read before the
next one. Every round carries the time, so Hands knows how long things took
and can work to the clock ("move the second hand each second"). What it hears
that is plainly said to someone else in the room it leaves alone. Ten minutes with nothing said and nothing to do ends Hands.

Takumi commands of risk 1 or 2 ask first, as the assistant's do; one that
needs `sudo` or a terminal opens in one after your yes, with any password on
its last card left out, since Hands sees that window too. A command handed to
`takumi terminal open` asks as well ([intent.md](intent.md)). What Hands types
into a terminal by itself does not ask. When the screen locks, Hands stops.

**Just before each act** the engine reads the screen again, cheaply: the
target part's states, role, name and extents through AT-SPI (0.3 to 0.4 ms in
the VM's GTK 3 window), and niri's window list (`see.glance()`, one `niri msg`
call) or the focused window (`see.focus_now()`, one call, before every batch of
keys). A part that moved by at most 32 pixels is still the one planned on; a
window that moved by more than 2 is not. What changed goes back to the model
as "Not done: … Plan again from the new screenshot", and the rest of that turn is not done either.

**A held act** keeps your yes as the exact act (`fp()` in the engine: the
part's id, role and name, or the window and point, the keys, or a hash of the
text) until it runs. Right before it runs the engine checks again: when the
target is gone, it looks again; when it is the same object under another name,
it asks you again, up to three times. The yes is dropped when the act ends,
done or not.

**Never the end of the session.** The engine refuses, before anything else, a
key whose chord is in its list (Takumi's binds in `defaults.kdl`, the console's,
the XF86 power keys, and the chords the home's `~/.config/niri/config.kdl` and
`~/.config/niri/takumi/*.kdl` bind to `quit` or to a lock, sleep or power-off
line, read when Hands starts), a part whose name reads so, a typed or filled
line that runs such a command, and the tools `power_off`, `power_restart`,
`power_logout`, `power_sleep`, `power_hibernate now`, `lock_main`, `session_*`
and `settings_erase`. Each refusal is a line in the record
(`{"refused", "why": "session"}`), and the words go to the Core as Hands'
reply. The commands themselves hold the line too: `takumi power off`,
`restart`, `logout`, `sleep`, `hibernate now` and `takumi lock` refuse with the
same words while Hands is on and its own last act (the `own` file) was under
1.5 s ago ([lib/hands-own.sh](../lib/hands-own.sh)), so a press Hands made on
the Core's own Shut down, or Enter on a Palette row it typed, ends nothing;
yours always go through.

**Fresh reads.** In at-spi2-core 2.62, libatspi keeps no copy of what apps say in
a process that runs no AT-SPI event loop, as the engine does not, until a call
turns caching on; `see.py` clears whatever it holds (`clear_cache`, 0.03 ms)
before listing the apps, before each walk and before each recheck, and never
sets a cache mask: a mask set on one app turned caching on for every other
app, whose reads then went stale, and one set on the desktop kept an app started
later from being found.

**You first.** The Core watches for input that is not Hands' own (an idle
monitor reset outside the moments Hands presses), writes `touched`, and the
engine pauses before its next act.

**Kept.** Each act is a line in Earlier, "Hands pressed Send in Mail",
"Hands ran takumi theme set ember · Undo", and `takumi hands undo <time>` puts
that one back. Screenshots live in memory and in
`$XDG_RUNTIME_DIR` only for the moment they are sent; the transcript of what
you said and the acts are kept in `~/.local/state/takumi/hands/` (the last
thirty sessions), never the pictures or the sound.

## How it is tested

`test/hands` runs the engine against a scripted model and fake hands: the
order of acts, a held send that waits for the answer, a touch that pauses,
the stop, the inbox read mid-act, the record in Earlier, nothing of the
screen kept, a secret field refused, teaching, both engines' requests against
recorded answers, a target that moved or vanished between the look and the
act, focus moving mid-sequence, every kind of session-ending key, button,
typed line and command refused, and a yes that no longer matches or is
offered for a second act. `test/hands-act` checks the eyes and hands against
recorded trees and a fake Wayland: the recheck, niri's cheap calls, keys in
batches, the cache cleared before a walk, a clipped part scrolled into view
before it is pressed; in the VM it drives a real GTK window through AT-SPI,
renames a button and sees it at once, and presses a row cut off by its
scrolled list after bringing it into view. The overlay is rendered offscreen with each kind of drawing.
The virtual pointer itself needs a running niri; it is checked by hand.

## Not done

- No live video: Hands looks again after each act, not continuously.
- Scrolling through the virtual pointer is not reliable in every app; Hands
  uses keys (Page Down) where it can.
- The models' clicks with a modifier held (Shift-click) press without it:
  Hands' pointer has no held key yet.
- A long session keeps its screenshots in the conversation, in memory, until
  Hands stops.
- Apps that name nothing (some games, some Electron apps without their
  accessibility switch) are worked by pointer and keys only.
- The checks before an act see niri's windows, not the shell's own surfaces:
  a press on the Core or the bar at a point is checked against the window
  beneath it (the Core's power entries are still refused, by the commands
  they run).
- Parts scrolled wholly out of a window are not listed, so they cannot be
  pressed by name until Hands scrolls to them by keys or the pointer.
