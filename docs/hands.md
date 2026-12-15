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

Typing goes to Hands from the Palette: while Hands is on, the Palette's first
row is "Tell Hands: <what you typed>".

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
mask") and it rings where to press and says why, then waits for you to press
it yourself before showing the next step; ask it to do it and it does.

Drawings stay until Hands moves on, is asked to clear them, or stops. With
Reduce Motion its pointer jumps instead of travelling.

## What it will not do without you

- **Anything that cannot be taken back** (sending a message, posting,
  paying, buying, deleting for good, submitting a form) waits on you: Hands
  stops with its pointer on the button and the Core asks "Send the email? ·
  Enter sends now · Esc stops", counting down three seconds (kept by the engine;
  the Core only shows it) before it goes on by itself unless "Always ask first" is on (`takumi hands confirm always`). A
  sent message says it cannot be unsent.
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
the list of windows from niri.

## The engine

Hands uses the assistant's engine and key when that is Anthropic or OpenAI
(`takumi hands setup anthropic|openai` sets one for Hands alone):

| Engine | Uses |
|---|---|
| `anthropic` | Claude's computer-use tool on the Messages API, with Takumi's tools beside it |
| `openai` | OpenAI's computer-use tool on the Responses API, with Takumi's tools beside it |

A model on this computer cannot see and press fast enough yet, and Claude
Code signed in with a Claude account has no computer-use tool, so with those
engines the Hands row says which key it needs. Screenshots of the screen go
to the engine's service while Hands works; that is said once, the first time.

`~/.config/takumi/hands.toml`:

```toml
engine = ""          # empty: the assistant's, when it can; or anthropic, openai
model = ""           # at pace default: empty for claude-opus-5-5 or gpt-6.2-sol
speed = "normal"     # its pointer: slow, normal or fast
pace = "default"     # default: the model above, medium effort; fastest: claude-haiku-5-5 or gpt-6.1-terra, low effort
confirm = "countdown" # countdown (three seconds) or always
listen = "held"      # held: while Super+Space is held; free: all the while Hands is on
words = "ink"        # the colour of its words: ink, accent or a theme colour name
```

A running Hands keeps its model and pace until it starts again.

## The commands

| Command | Does |
|---|---|
| `takumi hands` | starts Hands, or stops it when it is on |
| `takumi hands start` / `stop` | starts or stops it |
| `takumi hands tell <words>` | gives Hands an instruction, as typing in the Palette does, starting it when it is off (`--from typed\|voice-held\|voice-free`); `takumi hands <words>` does the same |
| `takumi hands go` | goes on after a pause (any instruction also ends a pause) |
| `takumi hands status` | what it is doing, as one line; `--json` gives `on, mode, step, engine, since, ready, why, speed, confirm, pace, listen, listening` |
| `takumi hands speed slow\|normal\|fast` | how fast its pointer travels |
| `takumi hands pace default\|fastest` | the model's pace: the engine's best model, or its quickest |
| `takumi hands confirm countdown\|always` | how it waits before what cannot be taken back |
| `takumi hands listen free\|held` | listen all the while Hands is on, or only while `Super+Space` is held |
| `takumi hands setup anthropic\|openai` | the engine and key for Hands alone |
| `takumi hands escape` | (hidden) what `Esc` runs while Hands is on: one press is given back to the app (`wtype -k Escape`), a second within 600 ms stops Hands; a call within 150 ms of its own give-back is an echo, neither given back nor counted |

## How it works

`takumi hands start` runs the engine, `lib/hands/engine.py`, in the
background. It and the shell talk through `$XDG_RUNTIME_DIR/takumi/hands/`:

| File | Written by | Holds |
|---|---|---|
| `pid` | engine | the engine's process |
| `state.json` | engine | `{"on", "mode": "listening\|working\|paused\|waiting\|stopping", "step": "<words>", "engine", "since"}` |
| `draw.json` | engine | what the overlay shows: `{"rev", "items": [...]}` (below) |
| `inbox` | `takumi hands tell`, the Core | one instruction a line, appended: `<typed\|voice-held\|voice-free><tab><words>`; a bare line is typed |
| `ask.json` / `answer` | engine / the Core | a question waiting on you (`{"id", "kind": "irreversible\|risk\|secret\|engine", "question", "detail", "countdown", "yes", "no"}`, with `undo: "never"` on what cannot be taken back and `risk`, `sudo` on Takumi commands) and your answer, `<id> yes` or `<id> no` |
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

A `words` item with `x` and `y` both 0 sits under the Core.

**Teaching.** Asked to show rather than do, the model calls `teach`: the
engine rings the place (id `t`) with words saying why, presses nothing, and
waits in mode `waiting` for your own press (a `touched` line that is not a
move, then 0.8 s of quiet) or new words; then it clears the ring and looks
again for the next step.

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
needs `sudo` or a terminal opens in one after your yes. When the screen
locks, Hands stops.

**You first.** The Core watches for input that is not Hands' own (an idle
monitor reset outside the moments Hands presses), writes `touched`, and the
engine pauses before its next act.

**Kept.** Each act is a line in Earlier, "Hands pressed Send in Mail",
"Hands ran takumi theme set ember · Undo". Screenshots live in memory and in
`$XDG_RUNTIME_DIR` only for the moment they are sent; the transcript of what
you said and the acts are kept in `~/.local/state/takumi/hands/` (the last
thirty sessions), never the pictures or the sound.

## How it is tested

`test/hands` runs the engine against a scripted model and fake hands: the
order of acts, a held send that waits for the answer, a touch that pauses,
the stop, the inbox read mid-act, the record in Earlier, nothing of the
screen kept, a secret field refused, teaching, both engines' requests against
recorded answers. `test/hands-act` checks the eyes and hands against recorded
trees and a fake Wayland, and in the VM drives a real GTK window through
AT-SPI. The overlay is rendered offscreen with each kind of drawing.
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
