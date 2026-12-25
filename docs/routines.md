# Ask and routines

Ask is Intent as a window of its own ([intent.md](intent.md)): you talk or
type, every step Intent proposes is a card you can read before it runs, and
what worked can be kept as a **routine** that runs again on demand or on a
schedule. The window shows and asks; the work is done by `takumi intent
ask` and `takumi routine`, which the tests run against fakes.

## The window

`takumi ask open` starts it (`qs -p shell/apps/ask.qml`, this checkout's
file first, else `/usr/share/takumi/shell/apps/ask.qml`). It is one window:
a second `open` brings the first forward through its IPC (`qs -p <file> ipc
call ask page ask|routines`, `... request <words>`) and niri's
`focus-window`. The Palette finds it as the app **Ask**
(`default/applications/takumi-ask.desktop`, its icon
`default/app-faces/takumi-ask.svg`) and the **Routines** row (`takumi
routine open`, found by "routine", "every morning", "at login"…).

Choose **Preferences** in the top bar or press `Ctrl+,` to adjust Ask.
Narrow, Standard and Wide cap the width of both the conversation and
the message field. Use the arrow keys to choose a width, then press
Escape or choose Done to return. Reduced motion limits movement in
Ask even when the system allows it. System follows Takumi’s setting.
Ask remembers both choices in `$XDG_CONFIG_HOME/takumi/ask.ini`
(usually `~/.config/takumi/ask.ini`). A request for approval brings
the conversation back without accepting the request.

The top band has three pages. Use `Ctrl+1` for Ask, `Ctrl+2` for Routines
and `Ctrl+3` for Models. Under the Ask field the current engine and
model open Models. **Earlier** or Ctrl+B toggles the history sidebar, which
overlays the transcript on narrow screens. Ctrl+F searches the loaded requests
and replies locally. Enter goes to the first match. Escape clears a search,
then closes the sidebar. The bin beside a conversation deletes it after
confirmation. **Clear history** asks before deleting all conversations.
Both remove associated Undo records and leave completed actions in place.
On narrow screens, a successful deletion closes the sidebar and returns
focus to the draft. Scrolling back or inspecting details pauses automatic
scrolling. The down arrow, a new request or an approval returns to the latest
conversation.

The plus button or Ctrl+Space in the field opens shortcuts. Choose an example
to put it in an empty draft, review it, then send. The menu also opens Routines
or Models without replacing an existing draft.

**Ask.** The conversations Intent wrote down, oldest at the top, the one going
on now at the bottom, and the field under them. Each conversation is:

- the request on the right, with its time; "From the Core" when it was asked there
  (typed, or `Super+Space` held and spoken: the window shows the words as
  they were heard, because Intent writes them down as the request);
- a card per step. Before approval the full command and summary are visible.
  Finished steps fold down to a quiet row with a title and result. Expand one to review the
  command, approval details and up to six lines of available output.
  A running step has a turning ring.
- a step that waits on you has an amber line at its left and "Waits for you",
  the only amber for it (its rim and the field stay neutral), whether it can
  be put back, "Asks for your password" only for a command that declares sudo,
  and **Approve** and **Skip**. Enter approves and Esc skips, except for a
  big change (risk 2): Shift+Enter or a press on Approve, never Enter alone;
- the answer in full ink; a failure in red, the only red in the window;
- **Keep as a routine**, after a conversation in which something worked.

Ask preserves paragraphs in longer answers, up to 12,000 characters.
These use a single JSON card whose title is rendered as plain text. The Core
keeps the short answer format. After an approval, both use the actual outcome.

**Copy** copies only the answer, excluding commands and step output.
**Edit request** puts a previous question back into the empty field. This
starts a new request only when you send it. Previous answers, approvals
and commands stay in history. Recording, an active request or a draft in
the field prevents recall. Sending returns the view to the newest request.

If a process ends before its last update, the live view marks an unfinished
running step as interrupted and unstarted steps as skipped. Finished steps
retain their results. Only a confirmation can enable a waiting step.

Questions that are not steps (a Wi-Fi password, "Keep this?" with its
countdown, Claude Code's install) stand over the field with an amber dot, and the
field answers them; a secret is typed as dots and leaves the field as soon
as it is sent. Send and Enter both submit a typed answer. The field
shows the keyboard choices across as many lines as needed. In narrow
windows the date, step status and approval actions each have their own
line. Long commands wrap in full before approval. Ask also clears a secret
before the field returns to ordinary text if the question changes or the
command exits. An ordinary follow-up has its own input. When it ends
or the command fails, any partial answer is cleared and a request drafted
before the follow-up returns. Holding Enter or Esc
cannot answer successive questions. Esc clears a draft first. On an empty
text prompt or during work, Esc stops the conversation. Stop also discards
a request queued while that conversation was running.

The microphone is available when the draft is empty. Stop or Esc
cancels recording and transcription before a request is sent.
The microphone on the right of the field listens while it is held, as `Super+Space`
does ([voice.md](voice.md)): five bars follow your voice in the accent, "Let
go to send", "Writing it down on this computer…", and the words become the
request. A tap keeps the same recording open until you stop speaking or tap
the microphone again. Esc, the square Stop button, leaving the Ask page or
starting a command cancels the recording. If the speech model is missing,
**Set up dictation** opens the local installation and download prompts in
Ask. After setup, press the microphone again when you are ready to speak.

With no engine set up, or when Intent answers that it is not set up (exit 3:
no key, Claude Code missing), the page does not fail: it says why and offers
**Use Claude for the assistant** (`takumi intent setup claude`, through Claude Code),
with **Use an Anthropic key** and **Use an OpenAI key** beside it. The setup
talks in the window as it would in the Core.

**Routines.** One card per routine: its name, when it runs, how many steps,
the next run (from systemd), and how the last run went. When it runs is said in
your language and on your clock ("Every Monday at 7:30 AM"), and a time is typed
the way you write one ("7:30 pm", "19.30", "0730"); the file keeps `HH:MM`. A last run that
failed is red and says why, one that waits for you is amber with **Go on
from step n**. **Run now** runs it on the Ask page, as cards. **Pause** or
**Resume** (for a scheduled one), **Edit** (the schedule, each step's "Ask
before it runs, every time", removing a step) and **Delete**, which asks
first in place. With none, the page says how one is made.

## Keep as a routine

The sheet opens under the conversation and scrolls into view: a name (the
conversation's title), every step that ran and worked, each with a box to leave it out and
one to make it ask every time, and the schedule. **Keep routine** runs
`takumi routine keep <conversation id> <name> --only … --ask … --when …`; a
name already in use is said under the field in red.

A risk 0 step runs by itself unless you tick it. A risk 1 or 2 step changes
the system, may need your password or touches rooms and disks, so it asks
every time and its box is locked: a routine never holds an approval for it. So
does a step that opens a terminal with a command in it ([intent.md](intent.md)).

A routine runs once at a time. A lock left by a run that was killed is taken over by the next; a scheduled run that finds
it still going is skipped, and a notice says so. One that is stopped remembers the step it was stopped at.

## A routine

`~/.config/takumi/routines/<name>.toml`, written by the commands and readable
by people:

```toml
name = "Evening"
request = "turn on the night light and dim the screen to 40"
schedule = "daily 21:30"   # on demand · daily HH:MM · weekly mon HH:MM · login · plugged in · drive
paused = false

[[step]]
run = "takumi switch nightlight"
ask = false

[[step]]
run = "takumi install docker"
ask = true                 # a risk 1 or 2 step asks whatever this says
```

A step is one `takumi` line as Intent quoted it. Before anything runs, every
step is checked against the commands Intent may run (`intent_call` in
`lib/intent.sh`): a line that is not `takumi <group> <name>`, names a hidden
command, Intent's own, the MCP server, Ask, a routine, or a command that
prints a secret, stops the routine before its first step. Nothing in the file
ever reaches a shell.

## Schedules

`takumi routine schedule` writes the schedule and the routine's systemd user
units in `~/.config/systemd/user/`, `takumi-routine-<name>.*`:

| Schedule | Unit | Runs |
|---|---|---|
| on demand | none | when you press Run now, or `takumi routine run` |
| daily 07:30 | `.timer`, `OnCalendar=*-*-* 07:30:00`, `Persistent=true` | every day; a time missed while the computer was off runs when it is on again |
| weekly mon 07:30 | `.timer`, `OnCalendar=Mon *-*-* 07:30:00` | every Monday |
| login | `.service`, `WantedBy=graphical-session.target` | each time the desktop starts |
| plugged in | `.path` on `%t/takumi-battery` | when the charger comes: `takumi power battery` rewrites that file every two minutes, so within two minutes of plugging in |
| drive | `.path` on `%t/takumi-drives-open` | when `takumi drive watch` opens a USB drive or card |

Each service runs `takumi routine run <name> --scheduled`, with `--when
plugged` or `--when drive` for a path unit: those look at what changed and
run only when the charger has just come or one more drive is open (the
session's first look only remembers). Pausing disables the timer or path
unit; resuming enables it.

## A run

`takumi routine run <name> [--from <step>]` runs the steps in order. In the
window each is a card; at a terminal each runs there. A step that asks, asks
you, with `core_confirm` (`core_decide` for risk 2): no skips it and the rest
go on.

On its schedule nobody is there to say yes, so the run stops at the first step
that asks, keeps "waiting" with that step, and the notice says "Evening waits
for you at step 2: …". **Go on from step 2** (`--from 2`) continues it.

The first step that fails stops the routine; the steps after it never run, and
the run says which step and why, from the last line the command printed.

Every run, from any of these, ends with a notice: a message from **Routines**
through the notification server, so it stays in Everything today
(`notify-send`; without it, `takumi notice`). Its last run is kept in
`~/.local/state/takumi/routines/<name>.json`, and the whole run is written in
Intent's transcript with `via: "routine"`, so Ask shows it with the other
conversations. One run of a routine at a time.

A routine is yours: the model is never offered the `routine` or `ask`
commands, so it cannot run, change or make one.

## Commands

| Command | Does |
|---|---|
| `takumi ask open [--routines] [request]` | the window (hidden: the Palette finds Ask as an app) |
| `takumi routine open` | the window on Routines; the Palette's row |
| `takumi routine keep <conversation> <name> [--only 1,3] [--ask 2] [--when <schedule>]` | keep a conversation's steps that worked |
| `takumi routine run <name> [--from <step>]` | run it now |
| `takumi routine schedule <name> <schedule>` | when it runs |
| `takumi routine pause <name>`, `resume <name>` | stop or start its schedule |
| `takumi routine step <name> <step> ask\|auto\|remove` | one step asks each time, runs by itself (risk 0 only), or goes |
| `takumi routine remove <name>` | delete it and its units, after asking |
| `takumi routine list [--json]` | what the Routines page reads (hidden) |

Exit statuses: `keep` 0, 2 usage, 3 no such conversation or nothing in it
worked, 4 the name is in use, 5 not a schedule, 1 systemd refused; `run` 0
done or waiting on a schedule, 1 a step failed or cannot run, 2 usage, 3 no
such routine; `schedule` 0, 1, 2 usage or not a schedule, 3; `step` 0, 2, 3,
4 that step must ask; `remove` 0 (also when the answer was no), 2, 3.

## How the window talks to Intent

The window runs `takumi intent ask` and `takumi routine run` as conversations
(`TAKUMI_CORE=1`, [shell.md](shell.md)) with `TAKUMI_INTENT_STEPS=1`. Then,
besides `lib/core.sh`'s lines, they say `run <id>` once (the run's id in the
transcript, which Keep as a routine names) and `step <json>` each time a step
changes: `{n, line, title, summary, risk, state}`, the state `queued`,
`waiting`, `running`, `done`, `failed` or `skipped`, and for done and failed
`status` and `out`. In this mode each risky step is its own question, right
after its `waiting` card, instead of Intent's one question for all of them.
The Core never sets the variable and never sees these lines.

The window reads the last 1200 lines of the
transcript when it changes (grouped by run id in `shell/apps/Ask/History.js`)
and `takumi routine list --json`.

## Files

`shell/apps/ask.qml` (the entry; `Look` and `Parts` in `shell/apps/` are links
to the shell's own, because Quickshell loads nothing outside the entry file's
folder), `shell/apps/Ask/` (AskStyle, AskPreferences, AskState,
Talk, one conversation; Ear, the microphone; the pages, cards and sheet;
History.js), `lib/routine.sh`, `commands/routine/*`, `commands/ask/open`,
`test/routines`.

## Checked by

`test/routines`, with fake systemctl, notify-send, qs and niri and a fake
Anthropic API as `test/intent` has it: the steps' lines in order on a yes and
on a Skip, the Core never sent them; keeping a conversation (the file, a
risk 1 step locked to asking, `--only`, `--ask`, a name in use, a bad
schedule); the list's words and next run; a run in the window, on its
schedule up to the step that waits, `--from`, a no; a failing step stopping
the rest and saying why; lines that are not routed takumi commands refused
with nothing run, and a quoted argument arriving whole; each schedule's unit;
the charger and drive triggers; pause, resume, a step's ask, delete after
asking; opening the window new and when open; the Palette's Routines row; and
History.js's reading of a transcript under node.

Checked in the VM (`test/vm`, aarch64): the window loads and draws the
conversations, cards, words and the Routines page; real systemd took a
routine's timer (`list-timers` showing the next 07:30), its login service and
path unit, ran it from its service and deleted it. Not checked: a real Claude
or OpenAI answer driving the cards, the microphone on real hardware, and the
feel of the motion at full speed.
