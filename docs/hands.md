# Hands

Hands is the assistant working the computer with you, live. Say or type what
you want; it does it in front of you, in any app, while you keep talking,
correct it or take over. It can also show you how: it marks the place, says
why, and waits until you have done it.

It is Takumi's own: it acts through Takumi's commands first, through the
names apps give their buttons and fields second, and with the pointer and
keys last, so most of what it does is exact rather than a guess at pixels.
Every act it takes is written down in Earlier with where it came from, an
Undo where one exists, and nothing it saw or heard is kept.

## Starting and stopping

| Way | Does |
|---|---|
| `Super+Alt+Space` | starts Hands; while it works, stops it; while it only waits, brings its row back |
| "Lend a hand" in the Palette | starts it |
| **Stop**, last in its row in the Core | stops it at once; it is in the same place in every state |
| `Esc` twice, quickly | stops it at once; one `Esc` still reaches the app |
| moving the pointer or pressing a key yourself | pauses it: you have the computer until you say go on |
| "wait", "go on", "stop", typed or said | understood at once, in any of Takumi's languages, without asking its engine |
| `takumi hands stop` | stops it |

Holding `Super+Space` talks to Hands instead of the assistant; letting go
sends what you said. "Talk freely" in the Palette (`takumi hands listen free`)
keeps listening without a key while Hands is on, the microphone's privacy mark
showing all the while, and Hands ignores what is clearly said to someone else
in the room.

Typing in the Palette also works while Hands is on: "Tell Hands" is the first
row. Voice and text belong to the session you started them in. If the session
changes while speech is being transcribed, the result is discarded.

## What it shows you

One line. It begins under your own words in the Core, goes to the thing on the
screen they mean, and lies down under it. There it fills from one end to the
other, and when it is full the act happens: what is not filled yet is the time
you have left to say no.

**In the Core** ([shell/Core/HandsFace.qml](../shell/Core/HandsFace.qml)) your
sentence stands as you said it, the words being worked on first and underlined,
the rest after them in quiet ink. The line's colour says how it stands:

| The line | Means |
|---|---|
| in the accent | they are being done |
| amber | it waits for you: a yes, or a step it is teaching |
| grey | you have the computer, or it is done |
| a light running along a quiet line | it is looking, or thinking |

At the right is what you can do about it (**Go on**, **Next**, **Not yet**),
how far it is ("2 of 3"), the time and **Stop**. A press on your words makes a
field of them: type a correction and press Enter. Above the row stands what
does not fit on it: a question, answers to choose from, and, once all is done,
each act you may want back with its **Undo** and each that is final. The row
goes ten seconds after the end (later when there is more to read), unless the
pointer is on it. What waits for you stays until you answer or press **Close**:
a question Hands asked back, or why it could not go on. On and doing
nothing, Hands is a small mark just inside the privacy mark, which stays
outermost.

**On the screen** ([shell/Hands/Overlay.qml](../shell/Hands/Overlay.qml), a
layer above every window that never takes a press or a key):

- **the next act**: the line under the button, the row or the words it is about,
  and, where the window has room on that line, the words that finish its name
  ("Q3 Board Deck.pdf *to Pictures*"). A drag shows the way from one place to
  the other. What will be written stands in the empty field in quiet ink
  before it is written. The acts planned after it are named a step back. An
  act with no place on the screen (a command, keys) is said in the Core, with
  its time running under it;
- **words** beside what they are about, where the window is plain and no
  control is, in the colour that reads there; **notes** for several things at
  once, in one column whose lines do not cross; **a label** that finishes a
  thing's name; **a mark** under one thing and **an arrow** from one to another;
- **a plan**, ticked as it goes, and **a sketch** in simple strokes;
- **who is looking**: when a new window is shown to the engine it says so on
  that window's upper edge ("Claude is looking at this window").

What is drawn belongs to the window it was drawn over: it moves with it, and is
away while that window is out of sight. Where the screen leaves no room, the
words are said in the Core instead of over something. Drawings go when Hands
moves on, when you clear them (`takumi hands clear`) or when it stops. With
Reduce Motion the line does not travel: it is there, and fills.

**How long.** The first act of a task, and the first in another window, is
shown for a second; one that follows in the same window for a third of that.
`takumi hands speed` makes it more or less. If the thing moves meanwhile, the
line goes to where it is now and its whole time begins again.

**Show me, or do it.** Ask Hands to teach you ("show me how to add a layer
mask") and it marks where to press, says why and waits. It sees by itself when
you have done it. **Next** goes on without, **Do it for me** hands the step
back, and a question or a correction works too. A step nobody has done after
eight seconds is pointed out once more.

## What it will not do without you

- **Anything that cannot be taken back** (sending a message, posting,
  paying, buying, deleting for good, submitting a form) waits on you: the line
  under the button turns amber and stops part of the way, and the rest is
  yours: press the button yourself, say yes, or press **Not yet**. Who gets it,
  what goes with it and how much is paid are underlined too. It waits
  for as long as that takes, and with no answer nothing is sent. A press on the
  row gives the question the keyboard: it begins on **Not yet**, and an Enter in
  its first 600 ms is nothing. If you would rather it went on by itself,
  `takumi hands confirm countdown` gives you three seconds to stop it (kept by the
  engine; the Core only shows them). Only you can choose that: a model that asks
  for it needs your yes. A sent message says it cannot be unsent.
- **A yes covers that one act.** Hands keeps what you said yes to: the button (its id, role and name), or the
  window and the point, the keys, or a hash of the text. Just before it acts it checks that what is about to run
  is still that; if the screen turned it into something else (the button under the pointer now reads Delete), it
  asks you again about what is there now. The same when who gets it or what is attached changes while the question
  stands. A yes is never used for a later act, even the same one again.
- **It never ends your session.** Logging out, shutting down, restarting, sleeping, hibernating and locking are
  yours: Hands refuses them at once, asks nothing, and says "Hands does not end your session; do that yourself."
  That covers Takumi's lock and quit keys (`Super+L`, `Super+Shift+Ctrl+Q`), `Ctrl+Alt+Delete`, the power and
  sleep keys, any key your own niri config binds to `quit` or to a lock, sleep or power-off line, buttons named
  "Shut Down…" or "Lock Screen" anywhere and "Log Out", "Restart" or "Sleep" in the system's own windows, the
  same in a menu, a typed or filled line such as `systemctl poweroff`, and the commands `takumi power off`,
  `restart`, `logout`, `sleep`, `hibernate now` and `takumi lock`.
- **Takumi commands** keep their risk: risk 0 runs, risk 1 and 2 ask in the
  Core exactly as the assistant does ([intent.md](intent.md)).
- **What its engine is shown** is yours to choose: the screen, only the window in front, or no picture at all, only
  the names of its parts (`takumi hands sees`, or under the field in the Core).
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
3. **The pointer and keys**, from what it sees: it presses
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

It looks again after it has acted: a picture of the screen it works on, as
sharp as the engine can read it, with the focused window's named parts and
the list of windows from niri. The parts are read fresh from each app, never
from a copy kept by the accessibility library.

**It checks again just before each act**, without a new screenshot:

- a part to press, fill or choose must still be the same one, showing and
  enabled, with the same role and name. Moved a little, it is pressed where it
  is now; moved further while it was shown, it is shown again in its new place,
  three times at most;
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
One Claude Code process answers a whole session, so only the first step waits
for it to start; Codex is started for each step. If you redirect Hands while a
client is planning, its answer is dropped and Hands takes a fresh look before
planning the next step. Stopping Hands or locking the desktop also ends the
pending request.

`~/.config/takumi/hands.toml`:

```toml
engine = ""          # empty follows Ask when supported, or claude, codex, anthropic, openai
model = ""           # direct APIs only, empty for claude-opus-5-6 or gpt-6.2-sol
speed = "normal"     # how long each act is shown first: slow, normal or fast
sees = "screen"      # what its engine is shown: screen, window or names
pace = "default"     # default: the model above, medium effort; fastest: claude-haiku-5-5 or gpt-6.1-terra, low effort
confirm = "always"   # always: waits for your yes; countdown: three seconds, then goes on
listen = "held"      # held: while Super+Space is held; free: all the while Hands is on
words = "ink"        # the colour of its words: ink, accent or a theme colour name
```

A running Hands keeps its model and pace until it starts again. Claude Opus 5.6
is not offered to an organization that keeps no data: choose
`claude-opus-5-5` there. What you want of Hands every time
(`takumi hands always "Write in British English"`) is kept in your own words in
`~/.config/takumi/hands.md`.

## The commands

| Command | Does |
|---|---|
| `takumi hands` | starts Hands; when it is on, stops what it is doing, or brings its row back when it is doing nothing |
| `takumi hands start [--panel]` / `stop` | starts or stops it. The shortcut and Palette pass `--panel` to open the field. |
| `takumi hands tell <words>` | starts Hands if needed for typed instructions. Use `--session <id>` to require a specific live session, `--from typed\|voice-held\|voice-free` to name the source and `--` before literal instructions. A late speech result cannot restart Hands. |
| `takumi hands go` / `pause` | goes on after a pause, or to the next step it teaches; has it wait |
| `takumi hands clear` | takes away what it drew; it goes on working |
| `takumi hands sees screen\|window\|names` | how much of the screen its engine is shown |
| `takumi hands always [--remove] [words…]` | what it does every time, in your words; with none, lists them |
| `takumi hands status` | what it is doing, as one line. `--json` gives `on, mode, step, engine, provider, session, teaching, since, ready, why, speed, confirm, pace, listen, listening` |
| `takumi hands speed slow\|normal\|fast` | how long each act is shown before it happens |
| `takumi hands pace default\|fastest` | the model's pace: the engine's best model, or its quickest |
| `takumi hands confirm always\|countdown` | before what cannot be taken back: wait for your yes (as it starts out), or three seconds and go on |
| `takumi hands listen free\|held` | listen all the while Hands is on, or only while `Super+Space` is held |
| `takumi hands setup [claude\|codex\|anthropic\|openai]` | select a client or key for Hands alone. With no argument it asks. |
| `takumi hands escape` | (hidden) what `Esc` runs while Hands is on: one press is given back to the app (`wtype -k Escape`), a second within 600 ms stops Hands, counted from when the keys were pressed, however busy the computer is; one that comes back from `wtype` while it is sending is neither given back nor counted |

## How it works

`takumi hands start` runs the engine, `lib/hands/engine.py`, in the
background. It and the shell talk through `$XDG_RUNTIME_DIR/takumi/hands/`:

| File | Written by | Holds |
|---|---|---|
| `pid` | engine | the engine's process, in a file it keeps locked for as long as it lives, so the shell knows the moment it ends |
| `state.json` | engine | `{"on", "mode": "listening\|working\|paused\|waiting\|stopping", "phase": "look\|think\|act", "step", "task", "parts", "at", "asked", "words", "app", "output", "engine", "session", "teaching", "looks", "coming", "sees", "seen", "tally", "did", "since"}`; the head of `lib/hands/engine.py` says what each is |
| `draw.json` | engine | what the overlay shows: `{"rev", "items": [...]}` (below) |
| `inbox` | `takumi hands tell`, the Core | one instruction a line, appended: `<typed\|voice-held\|voice-free><tab><words>`, or what a button says, `control<tab><go\|wait\|clear\|stop>` |
| `ask.json` / `answer` | engine / the Core | a question waiting on you (`{"id", "kind": "irreversible\|risk\|secret\|engine\|choice", "question", "detail", "countdown", "yes", "no", "facts", "options"}`, with `undo`, how it goes back (`back`, `part`, `hand`, `never`, `nothing`), and `stays`, what does not ([undo.md](undo.md)), and `risk`, `sudo` on Takumi commands) and your answer, `<id> yes`, `<id> no` or `<id> 2`, the second of its options |
| `listen.pid` | `takumi hands start` | the loop that listens freely, while `listen = "free"` |
| `escape-sent` | `takumi hands escape` | from when to when it gave an Esc back, so one that returns is not counted |
| `own` | the engine's hands | a line for each act Hands injects, so its own input is not taken for yours |
| `touched` | the shell | a line `<ms> 1` when the seat comes to life, `<ms> 0` when it rests, `<ms> core` when the Core takes the keys |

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
{"id": "next", "kind": "next", "output": "eDP-1", "how": "press", "now": "reach", "name": "Send", "says": "Press Send", "x": 900, "y": 640, "w": 60, "h": 32, "hold": {"x": 900, "y": 640, "w": 60, "h": 32, "own": true}, "at": 1798170095226, "ms": 1330, "n": 1, "of": 3}
{"id": "t", "kind": "teach", "output": "eDP-1", "do": "press", "x": 420, "y": 160, "w": 40, "h": 40, "hold": {"x": 420, "y": 160, "w": 40, "h": 40, "own": true}}
{"id": "w", "kind": "words", "output": "eDP-1", "x": 480, "y": 164, "w": 160, "h": 26, "text": "Bold is here", "color": "ink", "size": 18, "ground": "#1c1f24"}
{"id": "n1", "kind": "notes", "output": "eDP-1", "x": 1000, "y": 80, "w": 220, "h": 90, "size": 15, "rows": [{"text": "Sends it", "x": 1000, "y": 80, "w": 80, "h": 21, "lead": [[900, 60], [990, 90]]}]}
{"id": "b", "kind": "label", "output": "eDP-1", "text": "Luke 0", "hold": {"x": 420, "y": 160, "w": 70, "h": 20}, "tail": {"side": "after", "x": 497, "w": 60, "text": "Luke 0", "size": 14}}
{"id": "c", "kind": "mark", "output": "eDP-1", "hold": {"x": 900, "y": 640, "w": 28, "h": 28, "own": true}}
{"id": "d", "kind": "arrow", "output": "eDP-1", "hold": {"x": 300, "y": 300, "w": 80, "h": 30}, "hold2": {"x": 520, "y": 410, "w": 80, "h": 30}}
{"id": "l", "kind": "list", "output": "eDP-1", "x": 1100, "y": 120, "w": 220, "h": 90, "title": "Swiss railway", "rows": [{"text": "Bold bars, not numerals", "done": true}], "now": 1}
{"id": "f", "kind": "sketch", "output": "eDP-1", "strokes": [[[100, 100], [180, 140], [260, 100]]], "boxes": [{"x": 300, "y": 80, "w": 120, "h": 90}], "color": "accent"}
{"id": "look", "kind": "looks", "output": "eDP-1", "text": "Claude is looking at this window", "x": 640, "y": 16, "w": 210, "h": 18, "size": 13}
```

`hold` is what the line lies under: the thing's own words or shape, read from
the picture of the last look ([ground.py](../lib/hands/ground.py), with
`python-pillow`). `now` goes `reach` (about to), `hold` (it waits for a yes),
`act`, `done`, `missed` (the screen changed) or `left` (you took the computer:
the line stays two seconds, still and grey). The head of
[show.py](../lib/hands/show.py) has every field. Where the line runs and how
far it has come is plain arithmetic in
[Line.js](../shell/Hands/Line.js); it goes round what is on the screen, from the
map beside the items.

When the compositor omits the position of a single tiled window, Hands uses
Takumi's centered column, the gap setting and the edge reserved for the Core.
This estimate is for guidance only. It cannot trigger a fallback click if
accessibility fails. If several tiles have no position, Hands still addresses
controls by name and says what it does in the Core.

**Teaching.** Asked to show rather than do, the model calls `teach`: the
engine publishes the mark (id `t`) and its explanation together, presses
nothing, and waits in mode `waiting` with `teaching` set. Once there was input
from you it looks whether the step is done: another window or title, the part
itself changed, or, where there is only a place, the picture there. A pointer
that only moved is no step done, and an idle wake alone never confirms one. If a
plan combines teaching with other actions, Hands shows only the first teaching
step and supporting annotations. It skips input, app commands and additional
steps anywhere in that plan. The explanation and the mark clear together before
the next screen check.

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
keys). A part that moved by at most 32 pixels is still the one planned on; one
that moved further is shown again first; a window that moved by more than 2 is not. What changed goes back to the model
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

**You first.** The shell writes down when the seat comes to life and when it
rests; the engine, which knows its own acts to the millisecond, tells your hand
from its own and lets go at once. An act that was being shown is not done.
While the Core has the keys you are talking to Takumi, not taking over: nothing
is pressed or typed until it lets go of them.

**Kept.** Each act is a line in Earlier, "Hands pressed Send in Mail",
"Hands ran takumi theme set ember · Undo", and `takumi hands undo <time>` puts
that one back. Screenshots live in memory and in
`$XDG_RUNTIME_DIR` only for the moment they are sent; the transcript of what
you said and the acts are kept in `~/.local/state/takumi/hands/` (the last
thirty sessions), never the pictures or the sound.

## How it is tested

Four suites run the engine against a scripted model, fake eyes and fake hands
([hands-fakes.sh](../test/hands-fakes.sh)). `test/hands`: the order of acts, a
held send that waits for the answer, the stop, the inbox read mid-act, the
record in Earlier, nothing of the screen kept, a secret field refused, teaching,
both services' requests against recorded answers. `test/hands-told`: an act told
before it happens, a touch or a word that stops it, a recipient that changes
while the question stands, a part that moves while it is shown.
`test/hands-checks`: a target that vanished between the look and the act, focus
moving mid-sequence, every kind of session-ending key, button, typed line and
command refused, and a yes that no longer matches or is offered for a second
act. `test/hands-act`: the eyes and hands against recorded trees and a fake
Wayland; in the VM it also drives a real GTK window through AT-SPI.

`test/hands-line` checks the line's arithmetic under node, and `test/parts` the row and
the drawing under a real mouse and keyboard, off screen
([hands-row.qml](../test/hands-row.qml)): Enter too soon, Esc, a choice, an
answer typed, Stop in one place, and nothing over anything else on a narrow
screen or with large text. `test/hands-shell` checks the files between the shell and the
engine. The virtual pointer itself needs a running niri; it is checked by hand.

## Not done

- No live video: Hands looks again after each act, not continuously.
- Scrolling through the virtual pointer is not reliable in every app; Hands
  uses keys (Page Down) where it can.
- The models' clicks with a modifier held (Shift-click) press without it:
  Hands' pointer has no held key yet.
- Apps that name nothing (some games, some Electron apps without their
  accessibility switch) are worked by pointer and keys only.
- The checks before an act see niri's windows, not the shell's own surfaces:
  a press on the Core or the bar at a point is checked against the window
  beneath it (the Core's power entries are still refused, by the commands
  they run).
- Parts scrolled wholly out of a window are not listed, so they cannot be
  pressed by name until Hands scrolls to them by keys or the pointer.
