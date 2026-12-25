# The terminal

Takumi's terminal is its own: a screen engine written for Takumi in C++
against Qt 6 (`native/terminal/`), and a window in Quickshell QML
(`shell/apps/terminal.qml`, `shell/apps/Terminal/`). `Super+Return` opens it,
and so does `takumi terminal open`. It is the default Terminal until you
choose another one (`takumi app default terminal`). The drop-down terminal
(`Super+Shift+Return`, `takumi window drop`) is one more window of it.

What makes it different from a plain grid of characters is that it knows
where each command starts and ends. The shell says so with marks, and
everything below is built on them.

## What it shows

- **The ledger.** A narrow column down the left. Beside each command, its
  line runs as tall as the command's output, with a reading at the top: how
  long it took (`2.4 s`), `exit 1` in red when it failed, or a running clock
  in the accent while it runs. Pointing at a command shows its actions: Copy
  output, Copy command, Run again.
- **The history strip.** A thin column down the right. Each command is a
  tick, and failed ones are red. The part on screen is drawn as a bracket.
  Click it to go to that place.
- **The pinned command.** When a command's output is longer than the window
  and you scroll into it, the command stays pinned at the top with its
  reading.
- **Failures are marked.** A failed command's lines lie on a faint red wash,
  so a failure is seen in the scrollback, not just in the exit code.
- **Tabs that read their state.** Each tab has a dot. It is the accent while
  something runs, amber when the tab waits for you (it rang, or a program
  asked for you while you were elsewhere), and red when its last command
  failed. The tabs share the room the bar has: opening one never widens the
  window, a long folder gives up the one above it first, and past the least
  width the row scrolls, with the tab in front always in sight.
- **The sentence.** Beside the tabs, one computed line reads the pane:
  folder and git branch, then how many commands ran, how many failed, and
  what is running now.
- **Where a command reaches.** A pane says, in amber at its top, when what
  runs in it reaches further than your own account: "as the administrator"
  for `sudo`, `doas`, `run0` and `pkexec`, and "on garden.local" for `ssh`
  and `mosh`.
- **Lines that meet.** Boxes, tables, bars and graphs (the line, block and
  dot characters, and the ends of a prompt's coloured parts) are drawn by the
  terminal, not by the font. They fill their cell exactly, so a box has no gap
  between two rows and a progress bar no seams. A cell is a whole number of the
  screen's pixels, at any scale, so a letter has the same shape wherever it
  stands.
- **A new width reflows.** When the window or a split changes width, long
  lines are broken again for it, in the history too, and what you were reading
  stays where it was. The prompt you are typing at is left to the shell, which
  draws it again itself. A full-screen program is told the new size, and the
  screen under it is reflowed for when it ends.
- **Letters as people write them.** Joined emoji (families, flags, skin
  tones), accents typed as marks and wide East Asian letters take the cells
  they should, and half a wide letter is never left behind.
- **A menu.** The right button, the Menu key or a finger held still opens it
  where you are: Open link and Copy link on a link, Copy, Paste, Select all,
  Copy output on a command, Find. The arrows walk it, Escape closes it.
- **Splits.** Each pane has corner marks, and the pane with the keys has
  accent ones. Drag the line between two panes to move it, and double-click
  the line to make the panes equal again.

## Keys

| Keys | What they do |
|---|---|
| `Ctrl+Shift+T` | New tab, in the folder you are in |
| `Ctrl+Shift+X` | Scratch tab: an empty folder, gone when the tab closes |
| `Ctrl+Shift+B` | Sandbox tab (below) |
| `Ctrl+Shift+N` | New window |
| `Ctrl+Shift+W` | Close the pane (it asks while something runs) |
| `Ctrl+Shift+D`, `Ctrl+Shift+E` | Split across, split down |
| `Ctrl+Tab`, `Ctrl+Shift+Tab`, `Ctrl+PgDown`, `Ctrl+PgUp` | Next and previous tab |
| `Ctrl+Shift+Left`, `Ctrl+Shift+Right`, `Alt+Shift+Up`, `Alt+Shift+Down` | Move between panes |
| `Ctrl+Shift+Up`, `Ctrl+Shift+Down` | Jump to the previous or next command |
| `Ctrl+Shift+F` | Find; Enter goes to the next match, and the field says which it is ("3 of 12") |
| `Ctrl+Shift+C`, `Ctrl+Shift+V`, `Super+C`, `Super+V`, `Shift+Insert` | Copy, paste |
| `Ctrl+Shift+A` | Select all |
| `Ctrl+=`, `Ctrl+-`, `Ctrl+0` | Bigger, smaller, back to the usual size |
| `Shift+PgUp`, `Shift+PgDown`, `Shift+Home`, `Shift+End` | Scroll the history |
| `Ctrl` + click | Open a link |

`Super+C` and `Super+V` arrive as the Copy and Paste keys
([harmony-keys.md](harmony-keys.md)). `Super+Z` arrives as `Ctrl+Z`, which a
shell reads as "suspend"; `fg` brings the job back. Double-click selects a
word, triple-click a line, and a selection is also the primary selection, so
a middle click pastes it. A selection dragged past the edge scrolls on.

On a touchscreen one finger scrolls, with a glide; a tap on a command shows
its actions; a finger held still selects the word under it, grows the
selection as it moves, and opens the menu when it lifts.

## Pastes are looked at first

A paste of one plain line goes in at once. A paste of several lines, or one
that holds something worth a second look, opens a sheet first. The sheet
shows the text with line numbers, says why it stopped in plain words, and
offers Cancel or Paste (red when there is a reason not to). The reasons are
in `shell/apps/Terminal/Guard.js`:

- It runs as the administrator.
- It runs a script straight from the internet (`curl … | sh`).
- It runs hidden, encoded commands (`base64 -d | sh`).
- It deletes folders without asking (`rm -rf`).
- It erases a disk or a file for good, or writes straight onto a disk.
- It lets anyone change these files (`chmod 777`).
- It starts processes until the computer stops.
- It runs text it builds as it runs (`eval`).
- It touches passwords or sign-in keys (`~/.ssh`, `.gnupg`, keyrings).
- It hides what it did from your history.
- It opens a shell to another computer (`nc -e`, `/dev/tcp`).

Hidden characters (zero-width spaces, text-direction overrides and control
codes other than tab and line ends) are shown as `⟨U+200B⟩`, and "Paste
without them" drops them. A pasted command that looks like one thing and
runs as another is the trick these catch. Pastes go in as bracketed pastes
([xterm](https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-Bracketed-Paste-Mode)),
with every escape byte inside the text removed, so the paste cannot end
itself early. A program that does not take bracketed pastes runs each line
as it arrives, so there any paste with a line end, even one at its end, is
shown first.

## Scratch and sandbox

A **scratch** tab starts in a new empty folder under
`~/.cache/takumi/terminal/` and removes the folder when the tab closes.
Folders left over from a terminal that crashed are removed the next time a
scratch tab opens.

A **sandbox** tab is for trying what you do not yet trust: a script from a
page, an installer, a downloaded program. It runs your shell in
[bubblewrap](https://github.com/containers/bubblewrap) with the whole system
and your home only to read, no network, its own `/tmp` and `/run`, and a
scratch folder as the one place it can write. It has its own processes: it
cannot see or signal yours. It cannot reach the desktop, D-Bus or your SSH
agent, and what its programs say stays in the pane: no clipboard writes
(OSC 52) and no notices (OSC 9, 777). A new tab, split or window opened from
it starts in your home, not in its folder. The pane says so at its top. When
bubblewrap is missing, or will not make the sandbox, the pane says so and
stays.

## For coding agents

Agents in a terminal (Claude Code, Codex and others) get what they need:

- **Synchronized output** (mode 2026). A program can draw a whole frame
  before the screen shows it, so long redraws do not tear.
- **Shift+Enter** sends a new line inside a prompt (`ESC` then Return), as
  agents expect, and Enter still sends.
- **Notices.** When a command that ran longer than 10 seconds ends while you
  are in another window, a notice says it finished or failed. OSC 9 and
  OSC 777 notices from a program become Takumi notices (at most one every
  four seconds, the newest kept, 200 characters), and the tab turns amber
  until you look.
- **OSC 52.** A program can put text on the clipboard, for example from an
  agent over `ssh`. Reading the clipboard this way is not allowed.
- **Run again** is one press for an agent's last test command. A command
  typed over several lines has none: typed back, its continuation prompts
  would run. What you had begun to type is taken out first and stands there
  again at the next prompt.

- **Keys told apart.** A program that asks for it (the first step of the
  [kitty keyboard protocol](https://sw.kovidgoyal.net/kitty/keyboard-protocol/))
  gets Escape, Ctrl+I and Tab, or Shift+Enter as different keys.
- **Questions answered.** A program that asks what this terminal is and which
  modes it knows (XTVERSION, DECRQM, device attributes) gets an answer at
  once, "no" included, and does not wait for one.

`TERM` is `xterm-256color`, `COLORTERM` is `truecolor`, `TERM_PROGRAM` is
`takumi` and `TAKUMI_TERMINAL` is `1`, so programs can tell where they run.

## The shell marks

The marks are the standard prompt marks, OSC 133
([FinalTerm's semantic prompts](https://gitlab.freedesktop.org/Per_Bothner/specifications/blob/master/proposals/semantic-prompts.md)):
`A` where the prompt starts, `B` where typing starts, `C` where the output
starts, and `D;<code>` where a command ended. OSC 7 gives the folder as a
`file://host/path` address with each special byte as `%XX`. Bash and zsh
print them from `default/shell/title.bash` and `title.zsh`, the same files
that set terminal titles ([the-strip.md](the-strip.md#a-terminals-title)).
`B` is written last: in bash by the prompt's last command, in zsh as the line
editor starts, so prompts that rebuild themselves each time (starship,
powerlevel10k) keep it. Colour questions (OSC 4, 10, 11 with `?`) are
answered with the colours the view draws.
Without the marks the terminal still works, but it has no ledger, no
strip and no per-command actions.

## The engine

`native/terminal/src/`:

| File | What it is |
|---|---|
| `screen.*` | the screen: cells, the scrollback with absolute line numbers, the other screen full-screen programs use, modes, and the commands found from the marks |
| `parser.*` | the escape sequence reader, the state machine from [vt100.net](https://vt100.net/emu/dec_ansi_parser): CSI, SGR colours including 256 and true colour, OSC 0, 1, 2, 4, 7, 8, 9, 10, 11, 12, 52, 133 and 777 |
| `keys.*` | keys to bytes, as xterm sends them |
| `session.*` | `TerminalSession`: the program on a pseudo-terminal (`forkpty`), reading and writing, a frame every 8 ms, the git branch from `.git/HEAD`, scratch folders |
| `view.*` | `TerminalView`: the painted grid, the cursor, selection, search, links (OSC 8 and plain addresses), mouse reporting, input methods |
| `plugin.cpp` | the QML module `Takumi.Terminal` |

The engine's own checks are in `native/terminal/test/engine_test.cpp`, with
a long random run and texts taken through one width after another. The view's
(fingers, the menu's place, selecting past the edge) are in `view_test.cpp`,
drawn offscreen. `test/terminal` builds and runs both where Qt's qmake is.

## Closing

Closing a pane, a tab or a window asks first while something runs in it. A
window opened with a program of its own (`takumi terminal open` with a
command) counts that program as running. What is closed is asked to end and
has five seconds to.

## Not yet

- A picture inside the terminal (sixel, kitty's images), and a file dropped or
  a picture pasted into it.
- A program's own progress (OSC 9;4) in the tab and the dock.
- Tabs back after a restart, moved by dragging, or named by you.
- Settings of its own: how much history is kept, the cursor's shape, the room
  around the text. A pane keeps 10,000 lines.
- Coloured underlines (SGR 58), a cursor that blinks, a window that stays
  after its command ends, telling a program that light turned to dark (mode
  2031), and the rest of the keyboard protocol.

## Building

`takumi terminal build` builds the engine in the checkout with Qt's qmake
and make, and `takumi terminal build --check` also builds and runs the
engine's checks. The installer (`install/steps/20-system.sh`) and the
`takumi-shell` package (`packaging/PKGBUILD`) build it and install it to
`/usr/lib/qt6/qml/Takumi/Terminal/`.

Every build goes through `lib/terminal.sh`. It compiles one file at once for
each 800 MB of free memory, up to one per processor, and when a build stops it
goes on one file at a time before giving up: a compiler that runs out of
memory is killed, not told.

foot stays installed (under 1 MB) as the spare: when the engine is missing or
the window cannot load, `takumi terminal open` says so and opens foot, so
there is always a terminal to put things right from. It is not among the apps
in the Palette.

The spare does not stay for long. When the engine is what is missing,
`takumi terminal open` also starts `takumi terminal build --own` in the
background: it builds the engine from `/usr/share/takumi/source` into
`~/.cache/takumi/terminal-engine`, for this version of Takumi only, and a
notice says when Takumi's terminal is ready. A build that fails is tried again
a day later. What the compiler said is in `build.log` there, and in
`/usr/share/takumi/terminal-build.log` when it was the installer's;
`takumi debug` lists which terminal opens, and why.

`takumi terminal open` takes `--dir <folder>` (or `--dir=<folder>`) and a
command after `-e` or `--`, the words `xdg-terminal-exec` uses. With no
folder named, it opens where it was started. Started from home, as
`Super+Return` is, it opens in the folder of the terminal window in front.
All windows are one Quickshell process: a second `open` asks the running
one over `qs ipc` (`lib/call.sh`) for another window. The process ends with
its last window, and does not load again when Takumi's files change under it,
so an update never ends what runs in a terminal.

`./test/run terminal` checks the paste reasons and the readings
(`test/terminal.js`), `takumi terminal open` against fake programs, the
bash marks, and, where qmake6 and a compiler are present, builds the engine
and runs its checks.
