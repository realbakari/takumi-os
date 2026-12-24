# Focus

One press sets up a work session; it ends with a line on what you got done.
Focus is a window of its own (`shell/apps/focus.qml`, opened by `takumi focus
open` or the Palette's **Focus** row), and every part of it is a command.

## What it does

**Start.** You write what you are focusing on (optional), choose how long
(25, 50 or 90 minutes, or your own, up to 480), and press **Start 50 min**.
The line under the button says what will happen to your messages: "Do not
disturb until 10:50, except urgent messages", or "except Mum, Slack" for a kind
that lets someone through. Then:

- do not disturb goes on (or stays on), holding messages as it always does
  ([notifications.md](notifications.md#do-not-disturb));
- the session's time becomes a Takumi timer, `Focus · <intention>` in
  `reminders.tsv`, so the Core at rest shows what is left and Today counts it
  down, with no change to the Core ([time.md](time.md));
- a kind, if you chose one, opens its apps, changes the look, and lets its
  people through (below).

**During.** Ctrl+P pauses or resumes a timed session. It leaves a quiet-only
session alone. Only the current page accepts input while the view fades.
The window shows the intention and the time left as the one large
number, in minutes until the last minute, when it shows seconds: nothing ticks
while there is more than a minute to go. Under it, do not disturb and who still
gets through, then **Pause** and **End early**. Paused, the line says "Paused ·
the time waits for you" in amber, because it waits on you; the timer goes while
paused and a new one is set on **Resume**. In a short window (under 360 points)
the session is the intention, the number and the two buttons. The do not
disturb line wraps inside the column however narrow the window. The window
goes no smaller than 400 by 520, where the lengths keep to one line and Start,
its words and the week's line fit; more than that scrolls. The window's
bar says it in one sentence: "24 min left · do not disturb until 10:50"
("Paused · 24 min left" while paused); at Start, "This week 3 h 20 min · 5
sessions". A red line under a button says what failed, and goes when the page
changes.

**The end.** At the end a soft sound plays (`complete.oga` from the
freedesktop sounds, when installed) and a message says "Time is up: Draft the
intro · 50 min of focus · what did you get done?" with **Write what you did**,
which opens the window. Do not disturb and the look are back as they were
before, then the window asks **What did you get done?**: one line, optional.
**Keep it** writes it; **Done** with an empty field keeps nothing more.

**The week.** Under Start, this week from Monday to Sunday: a bar a day, the
minutes over it (tabular, the unit dimmer), today's bar in the accent, the
week's total at the top (when a day's column is too narrow for its amount,
every day puts its hours over its minutes), and the last three sessions with what they got done.
A bar grows when a session adds to it; with Reduce Motion it is simply there.
A week with nothing in it is one line saying what will appear. A session is
recorded in whole minutes and at least one, so one ended in its first seconds
is "1 min" on the end page, in the week and under Lately alike.

## Kinds of focus

A kind remembers a way of working. **Make a kind** under Start, or **Edit** on
a kind, opens its editor:

| Part | What it does while the session lasts |
|---|---|
| Name | shown as the session's intention when you wrote none |
| How long | the length Start takes when the kind is chosen |
| Opens | its apps, each chosen by its icon and name, launched on the empty workspace niri keeps at the end of the screen you are on |
| Look | a phase (dawn, day, dusk, night) and a theme, or each as it is |
| Do not disturb | on, or messages come in as usual |
| Who may still reach you | names: a message gets through when its app is named here, or its title names the person as a whole word ("Mum" in "Mum: are you free?", not in "Mumbai") |

Alarms, timers and urgent messages always come through: the shell shows any
message an app marks urgent, do not disturb or not.

Each kind is a file, `~/.config/takumi/focus/<name>.toml`, named from its
name in Latin letters and digits ("Deep work" is `deep-work.toml`); a name
with none ("執筆") is `kind-<checksum>.toml`, and a kind is found by the
`name =` line too. A name another kind has is refused, in the editor (Save
waits, with "There is already a kind called Writing" beside it) and by
`takumi focus kind save` (exit 4): nothing is replaced unasked. Changing a
kind under its own name saves over it.

```toml
# A kind of focus (takumi focus kind, docs/focus.md). Change it here or in Focus.
name = "Writing"
minutes = 50
apps = ["org.gnome.TextEditor", "firefox"]
theme = "washi"
phase = "dusk"
dnd = true
allow = ["Mum", "Signal"]
```

## Back exactly as it was

What a session changes is noted in `~/.local/state/takumi/focus/before` with
what was there, and put back at the end, early or on time:

- Do not disturb off before: the flag goes. On before: its file comes back as
  it was.
- The theme and the phase go back to yours.
- Each only while it is still as the session left it. A change you made
  during the session (do not disturb turned off, another theme chosen) is
  yours and stays.

The apps a kind opened stay open: your work is never closed for you.

## The assistant's summary

When an assistant engine is set up ([intent.md](intent.md)) and ready, the
question **What did you get done?** has **Summarise my session** under it, and
the line beside it says what it sends before you press: "Sends what you meant
to do and the windows in front during these 50 minutes to Claude. Nothing is
kept until you keep it." With no engine the button is not shown.

The press runs `takumi focus draft`: the intention, the minutes, and the apps
and window titles that were in front during the session (at most twenty,
longest first, from Earlier's app history read through `takumi earlier day`,
never the file itself) go to the engine with a short instruction to answer in
one line. Start with an empty field. Typing while you wait keeps your own
words and discards the suggestion. You can edit, keep or clear the line.
Nothing else from the day is sent: no copies, no messages, no windows from
before or after the session. Claude Code runs with no tools and keeps no
session; the APIs are asked once, with no tools. The transcript
(`~/.local/state/takumi/intent/transcript.jsonl`) notes that a draft was asked
for, with the intention, never the titles.

## The Palette

| You type | Row | Runs |
|---|---|---|
| focus | **Focus** (the app), **Start focusing**, **End focus** | `takumi focus open`, `takumi focus start` (asks the intention in the Core), `takumi focus end` |
| do not disturb for an hour | **Do not disturb for an hour** | `takumi focus quiet` |
| deep work | **Focus** and **Start focusing** (their words) | as above |

`commands/palette/focus` answers the rest once the Core asks it (below):
"focus" lists your kinds and 25, 50 and 90 minutes; "focus 50 the intro" is one
row, **Focus for 50 min: the intro**; "deep work" is 90 minutes; "dnd for 30
min" and "quiet for 2 hours" are quiet sessions of that length. While a session
is on, its **End focus** and **Pause focus** (or **Resume focus**) come first
and nothing new is offered.

A quiet session (`takumi focus quiet [minutes]`) is do not disturb with an end:
no intention, no question and no line in `focus.tsv`. At its end do not disturb
goes back as it was, and the Core says how many messages came in, as it does
whenever do not disturb turns off.

## What the Core reads

At rest the Core shows a session as a mark of its own, beside the timers
(`shell/Core/Rest.qml`, `focusSeg`; read by `Sources/Poll.qml`):

- **running**: the leaf and what is left (`24:10`), resting on it says what
  it is for and when it ends; the timer mark beside it steps aside while the
  next timer to ring is the session's own;
- **paused**: the leaf and what is left, fainter;
- **ended**, waiting for "What did you get done?": the leaf and **Done** in
  amber, the one thing waiting on you.

A press opens Focus. **Do not disturb** shows as before, the struck bell,
from `~/.local/state/takumi/dnd`. The mark and the Palette's rows above read:

```
$XDG_RUNTIME_DIR/takumi-focus     key=value lines, a copy of the session, gone when none is on
  state=running|paused|ended      ended: waiting for "What did you get done?"
  intention=Draft the intro
  kind=Writing
  minutes=50                      the length chosen
  started=<epoch>
  ends=<epoch>                    while running
  left=<seconds>                  while paused
  focused=<seconds>               counted so far (before the current run, while running)
  resumed=<epoch>                 when the current run began
  timer=<id>                      its line in reminders.tsv
  quiet=yes                       a quiet hour
```

and one line in `shell/Core/Providers.qml`'s `builtin`, beside Time:

```js
{ kind: "Focus", weight: 0.95, icon: "leaf", cmd: q => ["takumi", "palette", "focus", q],
  accept: (q, l) => q.length >= 3 && hasAny(l, ["focus", "deep work", "concentrate", "pomodoro", "do not disturb", "dnd", "quiet"]) },
```

## Do not disturb, letting people through

Focus writes its list into the flag file `takumi switch dnd` keeps, one
`allow<tab>name` line each after a comment line. `shell/Sources/Notices.qml`
reads those lines when a message comes in while do not disturb is on and hands
them to `CoreState.letsThrough`, which `place()` asks before counting the
message instead of showing it. A flag made by `takumi switch dnd` is empty, so
nobody is let through, as before.

## How the end is heard

The session's timer is an ordinary Takumi timer, so `takumi remind fire` runs
at its moment (`takumi-timer-<id>.timer` in your systemd, calendar time, so it
comes on waking from sleep). Fire asks `takumi focus ring <id>` first whenever a
session is kept; Focus ends the session and says so, and fire stops there.
Any other timer rings as before. `takumi remind restore` at login puts a
session's timer back after a restart, and the session (kept in
`~/.local/state/takumi/focus/session`, not only in the runtime folder) ends
on time with do not disturb put back. `takumi timer stop` stops a session's
timer too: the session then ends early the next time Focus reads it.

## Files

```
lib/focus.sh                                the session, kinds, the record, the week, the draft
commands/focus/*                            start, quiet, end (in the Palette); open, pause, resume, note, state, week, ring, draft, kind (hidden)
commands/palette/focus                      the Palette's focus rows
shell/apps/focus.qml, shell/apps/Focus/     the window (qs -p); Look and Parts through shell/apps' links
default/applications/takumi-focus.desktop   its app entry: the Palette row "Focus"
default/app-faces/takumi-focus.svg          its icon
~/.config/takumi/focus/<kind>.toml          your kinds
~/.local/state/takumi/focus/session         the session (key=value), kept through a restart
~/.local/state/takumi/focus/before          what it changed and what was there
~/.local/state/takumi/focus.tsv             one line a session: when, minutes, intention, outcome, kind, start epoch
$XDG_RUNTIME_DIR/takumi-focus               the session, for anything that shows it
```

## Commands

```
takumi focus start [minutes] [intention] [--kind name]   0 · 2 usage · 3 no answer · 4 one is on · 5 no such kind · 1 no timer
takumi focus quiet [minutes]                             do not disturb for an hour, or that long
takumi focus end                                         0 · 4 none is on
takumi focus pause | resume                              0 · 4 not running / not paused
takumi focus note [what you got done]                    0 · 4 none waits
takumi focus state | week                                JSON for the window
takumi focus kind list | apps | save ... | remove <name>
takumi focus draft                                       0 · 3 no assistant · 4 none waits · others as takumi intent ask
```

## Testing

`test/focus` runs anywhere, against fake systemd, niri, notify-send, gio, qs
and Claude Code and fake theme, phase, notice and earlier commands: a session
and its timer, do not disturb on and back (off before; on before, kept as it
was; turned off by you during it, left off), a kind's apps on the empty
workspace and its look there and back, a theme you chose during it kept,
pause and resume counting only the time worked, the end through `takumi
remind fire` ringing once as Focus while other timers ring as timers, a
stopped timer ending the session, a quiet hour, the outcome in `focus.tsv`,
the week, the draft sending only the session's own windows, the Palette's rows,
the shell letting a chosen person through (CoreState's own function under
node), and the window's contract (its title, its imports, no reserved ids).
Whether the window draws as described, the sound plays and the Core's timer
mark shows the session needs a real session.
