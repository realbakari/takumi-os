# Workshop

Every coding agent on this computer, live: what it changes, what it runs, what it waits for, which apps and
servers it started, and what it leaves behind. Claude Code, Codex, OpenCode and Gemini CLI, whether Takumi
opened them or you did. Everything stays on this computer, in memory, and is gone when you sign out.

```
takumi workshop open [worlds|pages]   the window (hidden: its way in is the Palette row "Workshop")
takumi workshop watch [--once]        what the window reads, a line of JSON each (hidden)
takumi agent connect [agent]          let the Workshop hear an agent you start yourself; asked first
takumi agent disconnect <agent>       take that out again
takumi agent clear [path…]            take away the temporary files agents left; kept a day, so it can be undone
takumi agent restore <file>           a setting of yours as it was before the agent that changed it began
takumi agent back --at <time> <folder>   a project's files as they were at a moment
```

## The window

**The sentence** in the bar says the whole of it: "1 waits for you · 2 agents at work · 12 files changed".

**Worlds.** Each project is a world, and its folders are its land: a folder with more files has more of it, and
the same project is always the same world. A file an agent changed is a light standing on its folder, taller the
more of it changed, dimmer as it ages. The agent itself is the bright point on the file it is in, and flies to
the next with a trail behind it. The world turns to face the work. Beside it: each agent, the file it is in, a
line of the change, what you asked for, how far through its own steps it is. Projects where something else goes
on are smaller worlds at the side; the one that waits for you is amber.

**Who waits for you** stands in a strip over both views: the agent, its project, how long, the whole of what it
asks (four lines, then it scrolls), and **Go to it**, which brings its own tab and window forward (`takumi agent
show`). With several waiting, **Next** goes through them, the longest first.

**What goes round a world** is what its agents left outside the project: temporary files are rocks, larger for
larger ones, and apps and servers they started are moons, with their port. Press one for what it is, whose, and
its button.

**Two agents in one file** within a quarter of an hour turn amber, and each says "Codex changed this file too".

**Pages.** The changes themselves, as pages: the newest in front with its lines, the ones before it behind, the
other agents to either side. Under them what you asked, its steps, what it ran and how that went, and what it
left outside.

**The time bar** runs along the foot, the last minutes wide and the hours before them closer together. Each
change is a bar, each failure red, each wait an amber line. Press or drag to go back: both views show the work
as it was then, and **Put n files back to here** makes the folder so again: a snapshot is
kept after every change an agent reports. When there is none that late, the button says the time it goes back to.
What is there now is kept first, so
Undo names that exact snapshot even if an agent takes another one. While you move between projects
and times, the button appears only after the selected project's file count comes back.

| Key | What it does |
|---|---|
| `Left` / `Right` | the change before, the change after |
| `End` | back to now |
| `Up` / `Down` | in the pages, the agent before or after |
| `Shift` and an arrow | turn the world |
| `Ctrl+1`, `Ctrl+2` | Worlds, Pages |
| `Esc` | a step back: a rock let go, the past to now, the pages to the worlds |

**Stop all** is `takumi agent stop` ([development.md](development.md#stopping-every-agent)); **Let them go on** ends it.

## Limits

Under the worlds and the pages stands what is left of each agent's own limits:
the figure, a line of it, and in words which limit, when it resets and when it
runs out at this pace. The mark on the line is how much of the limit's time is
left: a line that ends short of its mark is being used faster than it comes back.
A low window shows only the limit with the least left. `takumi agent limits` says
the same, and one of them can stand in the Core ([shell.md](shell.md#readings-you-keep)).

- Takumi asks nobody and reads no sign-in. Claude Code gives its figures only to
  its [status line](https://code.claude.com/docs/en/statusline), so
  `takumi agent statusline` keeps them (`agents/limits/claude.json`). It is put in
  by `takumi agent connect`, and by `takumi agent run`, only where you have no
  status line of your own. If you have one, pass its input on:
  `takumi agent statusline < saved-input >/dev/null`. Codex writes its figures in
  its session records. Workshop reads up to 256 KiB from the end of each of
  the five most recently modified regular records and skips unreadable files
  and malformed lines (`lib/workshop/limits.py`).
- So a figure is as old as the agent's last answer here, and work done on another
  computer shows after the next one. It always says its age. After a reset
  it shows a dash until the agent answers.
- The forecast carries on the average pace since the limit began. It is only made
  from a figure under half an hour old, with a twentieth of the time gone.
- At a tenth left the Core says so, once for each limit until it resets
  (`limits_warn`).
- OpenCode and Gemini CLI give no figures Takumi knows how to read.
- **Their logos.** Anthropic and OpenAI let nobody hand out their logos without
  permission ([Anthropic](https://www.anthropic.com/legal/trademark-guidelines),
  [OpenAI](https://openai.com/brand/)), so Takumi ships none and draws none. When
  the maker's app or your icon theme has brought one, it is shown as it is
  (`Faces.agent`): an icon named `claude` or `codex` in
  `~/.local/share/icons/hicolor/scalable/apps/` is enough.

## Running agents

Workshop checks your local processes on opening and about every two seconds
afterward. It recognises Claude Code, Codex, Gemini CLI and OpenCode by their
program or script entry point. A launcher and its helper share one card.
A session reported by a hook takes precedence. Live sessions always take
priority over the history of completed sessions.

**Running** means the process exists. It can be waiting at an empty prompt.
Before an agent reports activity, Workshop shows its folder, processor use,
memory and the window it came from when known. The graph shows up to 30 recent
samples. Processor use is measured in shares of a single core and can exceed
100%. Memory is the sum of the resident sizes of the matching processes,
so shared pages may count twice. The figures exclude unrelated child programs.

Discovery alone keeps these readings in memory, reads no project contents
and makes no changes to the agent. A session seen this way disappears when it
closes. Workshop cannot see a remote process over SSH or infer prompts,
approvals or file authorship from processor activity. **Connect** enables
detailed reports for compatible agents.

## How it hears an agent

| Agent | Opened by Takumi | Started by you |
|---|---|---|
| Claude Code | its [hooks](https://code.claude.com/docs/en/hooks), given for that session alone | once connected: `~/.claude/settings.json` |
| Codex | its folder, and the end of each turn | once connected: `~/.codex/hooks.json` ([hooks](https://learn.chatgpt.com/docs/hooks)); Codex asks you once to trust it, with `/hooks` |
| Gemini CLI | Takumi does not open it | once connected: `~/.gemini/settings.json` ([hooks](https://geminicli.com/docs/hooks/reference)) |
| OpenCode | its folder | running process only |

**Connected** means a few lines of Takumi's in that tool's own settings, each running `takumi agent hook <agent>`.
Nothing is put there without a yes. The rest of the file stays as it is, `takumi agent disconnect` takes out only
those lines, and when nothing else changed in between the file is byte for byte what it was. Settings that
cannot be read are left alone.

An agent launched through Takumi that does not say what it does is read from its project's folder every few seconds: which files changed
and which lines, through Git. The window says so. Who changed a file is then a judgement: one agent alone at
work in the folder is taken to be it, and with several, or none, nobody is named.
Project scans list symbolic links without following them for a preview. Hooks
also omit previews for links and for patch moves from a protected filename.

**An agent asks in its own window.** Takumi cannot answer its question for you, so the button is **Go to it**.

## What is outside its project

Linux does not write down who made a file, so each one says how that is known:

| It says | Because |
|---|---|
| made by Claude Code | the agent, or a program it started, has it open; it named the path in a command; or it lies in the temporary folder Takumi gave that agent (`/tmp/takumi-agent-…`, taken away when the agent ends with nothing in it) |
| most likely made by Claude Code | it appeared while that agent, and no other, was running a command |
| Takumi cannot tell who made it | several could have, or it came while an agent worked and ran nothing. It is never cleared with the others |

`/tmp` and `/var/tmp` are looked at, and what an app of yours has open there is left out. `~/.cache` and other
folders are not. Clearing moves files to `~/.local/state/takumi/agents/cleared` for a day; what a program has open
stays. What an agent left is still listed after it has ended.

**Your own settings.** A short list that reaches past a project (`.gitconfig`, `.npmrc`, `.bashrc`, `.ssh/config` and
others: `WATCHED` in `lib/workshop/outside.py`) is copied as it is at the agent's first word, in memory and
readable by you alone. One that changed is shown, and **Put it back** restores it.

## What is written down

An agent's record is `$XDG_RUNTIME_DIR/takumi/agents/<session>.events`, a line of JSON an event: a prompt's first
words, a file with up to 14 lines of the change, a command and how it ended, a question. When the agent ends it
moves to `past/`, where the last forty stay until you sign out. Files that hold secrets (`.env`, keys,
credentials) are named, never shown, and what looks like a password, a token or a key in a command or a line is
left out before it is written. That is a guess by shape: a secret that looks like an ordinary word is not
recognised.

## How it is drawn

The worlds are Takumi's own (`native/terminal/src/world.cpp`), in the native module the terminal uses too
([terminal.md](terminal.md)): one list of triangles, drawn at once, on the graphics card or without one. They are
redrawn only while something moves; at rest nothing is. With Reduce motion they turn and fly at once. Without
the module the window opens in its pages.

`lib/workshop/watch.py` checks records twice a second, processes about every two seconds and
project changes at most every four seconds. It skips malformed events, waits for a partial line
to finish and starts fresh if a hook replaces its record or a process number is reused.
It runs only while the window is open. `shell/apps/Workshop/Read.js` works out what a moment shows.
`test/workshop` checks all of it.
