# The Strip

Takumi's desktop runs on [niri](https://github.com/niri-wm/niri) 26.04, a
scrolling Wayland compositor written in Rust. We call its layout the Strip.
Every niri setting named here is in niri's own wiki
(<https://github.com/niri-wm/niri/wiki>), and Takumi uses only what 26.04 has.

## Switching windows

Tap Super+Tab or Alt+Tab to go back to the last window; nothing is drawn.
Hold the modifier for 120 ms (`Style.switchDwell`) and the windows show, most
recently used first, on the screen you are on: each app's icon and name with
what is in it, and under them the whole title of the one chosen, its
workspace, its screen when there are several, and what a coding agent in it
wants. A window that waits for you has an amber mark. Letting go goes there.

| Key, while it is held | What it does |
|---|---|
| `Tab`, `→`, `↓` | the next window |
| `Shift+Tab`, `←`, `↑` | the one before |
| the key above `Tab` | only this app's windows, next; with `Shift` before |
| `Home`, `End` | the first, the last |
| `1` to `9` | go to that one in the row at once |
| letters | find: only the windows they fit stay in the row |
| `Enter`, `Space`, a click or a tap | go there at once |
| `Delete` | close the one chosen, and go on choosing |
| `Esc` | clear what was typed, else stay where you are |

`Sources/Switching.qml` decides, `Look/Recent.js` holds the rules (run by
`test/logic`), `Core/Switcher.qml` draws. The order is niri's own
(`focus_timestamp` of [its windows](https://niri-wm.github.io/niri/niri_ipc/struct.Window.html)),
taken once at the first press, so the row never reorders under you. While the
screen is shared, no title shows.

Typing matches the start of any word in the app's name, the title, the
workspace and the agent in the window; "waiting" and "working" find agents by
what they are doing (`Atlas.js`, `hit`; the map in `Super+O` finds the same
way). The best fit is chosen, so `Super+Tab`, two letters and letting go is a
whole switch. When nothing fits, letting go stays where you are.

While Super is held, the keyboard's own layer turns C, X and V into copy, cut
and paste, and lifts Super for the letters it gives Ctrl
([harmony-keys.md](harmony-keys.md)). `Recent.letter` reads them as letters
again, and `Switching.letGo` waits 20 ms: a Super let go together with another
key pressed is the layer, not a hand.

niri tells no program that a key was let go. So the first press writes a line
to `$XDG_RUNTIME_DIR/takumi-switch-key`, and the shell takes the keyboard with
a surface of one clear pixel. That surface always exists, under everything,
because making one takes as long as a tap. A tap can be over before the
keyboard arrives, and then no key would ever be let go: Wayland names the keys
still down in [`wl_keyboard.enter`](https://wayland.app/protocols/wayland#wl_keyboard:event:enter),
Qt reads past them, and `HeldKeys` in the native module
(`native/terminal/src/held.cpp`) reads them, and hears the key let go when Qt
is not ready to. The shell keeps the keyboard 60 ms more, until niri is in the
new window, so nothing you type goes into the old one. Where that module is not built,
the switcher waits for the next key and gives up after two and a half
seconds. While something asks you (an approval), a press only goes to the last
window.

niri's own [recent windows](https://github.com/niri-wm/niri/blob/v26.04/docs/wiki/Configuration%3A-Recent-Windows.md)
is off: its frame, its font and its words cannot be changed. Only niri can draw
live pictures of windows, so Takumi's switcher has none; `Super+O` does.

## The model

- Each monitor shows a **strip**: an endless horizontal row of columns.
- A column holds one window, or several stacked vertically.
- New windows open to the right of the focused one at a default width
  (half the screen). Nothing else moves. Nothing overlaps.
- You scroll the strip with `Super+Left/Right`, a three-finger swipe, or
  `Super+scroll`. The focused column is always fully on screen.
- Workspaces are strips stacked vertically. `Super+Up/Down` on the edge of a
  column moves between them. `Super+1..9` jumps.
- `Super+O` opens the Overview: every workspace, every column, zoomed out,
  with what each one is about beside it ([Your work](#your-work)).
  So does the pointer at the very top-left corner of a screen (a hot corner,
  below).
- The Core, the status capsule, floats at the bottom centre (or the top
  centre, `takumi switch capsule top`), shows the strip
  as a row of app icons, one per column, and slides away when a column
  fills the strip. Click an icon to go there or middle-click to close
  its window. See [shell.md](shell.md).

What you never do: choose a split direction, resize a neighbour by accident,
or lose a window behind another.

## Column widths

`Super+R` cycles a column through a third, a half, two thirds; a small or a very
wide screen has steps of its own, and a small one opens windows at two thirds
([display.md](display.md#small-and-wide-screens)). `Super+M`
maximizes it to the full strip width. `Super+Shift+M` goes truly fullscreen.
`Super+Ctrl+C` centres the column and shows its neighbours as peeks.
`Super+Shift+P` (`takumi window pop`) pops the focused window out to float at
a comfortable size and puts it back on the strip on a second press. On
subsequent pops, niri restores the window's last floating geometry. Only
window IDs are recorded, in `$XDG_RUNTIME_DIR/takumi/popped-<socket name>`.
Passing explicit dimensions always resizes the window on the way out.
`Super+Shift+Ctrl+W` (`takumi window close-all`) asks every open window to
close gently and returns to workspace 1. Compact utilities (Calculator, Drop,
LocalSend, Satty, Steam, Open/Save dialogs) open floating at their natural
size, and pressing `Super+Return` inside a terminal opens the next terminal
in that shell's working folder.

## Tabs

`Super+G` (`takumi window tabs`) shows the column you are in as tabs: its
windows share the whole height and one shows at a time, with a strip of tabs
along its top in the theme's colours. `Super+[` brings the window on the left
into the column and `Super+]` takes one out, as for stacked windows;
`Super+Up` and `Down` go through the tabs. A column with one window shows no
strip. `Super+G` again stacks them. niri draws the strip (`tab-indicator` in
`defaults.kdl`: on top, inside the column so it never covers the next one;
its colours in `niri-theme.kdl`). G is free of Harmony's keys.

### A terminal's title

A terminal's title is what its window is called in the Overview, the
Palette's window rows and the switcher, so it says what the terminal is doing:
the folder (as `~/Work`) at the prompt, and the command line while one runs
(`htop`, `ssh pi`, cut at 80 characters). Bash and zsh read
`/usr/share/takumi/default/shell/title.bash` or `title.zsh` (from
`default/shell/`), which a migration adds once to `~/.bashrc` and, if you use
zsh, `~/.zshrc`, behind a line marked `# takumi: terminal titles`; delete the
line to keep your own. The title is the standard OSC 2 sequence
([xterm control sequences](https://invisible-island.net/xterm/ctlseqs/ctlseqs.html)),
set from `PROMPT_COMMAND` and `PS0` in bash
([bash prompting](https://www.gnu.org/software/bash/manual/html_node/Controlling-the-Prompt.html))
and from `precmd` and `preexec` in zsh
([zsh hook functions](https://zsh.sourceforge.io/Doc/Release/Functions.html#Hook-Functions)).
The same files print the marks Takumi's terminal reads, where each command
starts and ends and which folder you are in (OSC 133 and OSC 7,
[terminal.md](terminal.md#the-shell-marks)); other terminals ignore them.
`test/window` runs both against a fake home.

## Names, and where an app opens

`takumi window name Work` names the workspace you are on (in the Palette,
**Name this workspace**, which asks). The capsule shows the name in place of
its number, as a capsule as wide as the word, and a named workspace shows
there even when it is empty. `Super+number` still goes to it by place. niri
renames the workspace first (`set-workspace-name`), then the name is written
to `takumi/workspaces.kdl` (`workspace "Work"`), so after a restart it is
there again; because niri already has it, it does not add another at the top.
A name is never only a number, since niri reads a number as a place, and two
workspaces never share one, letters in any case. `--off` takes it away.

`takumi window place com.slack.Slack Chat` (**Always open Slack on Chat**,
offered for the app you are in, once for each named workspace) writes an
`open-on-workspace` rule to `takumi/places.kdl`. Only a named workspace can be
named in a rule; when it is not there, the app opens where you are. Renaming a
workspace takes its apps along; taking the name away lets them go. What you
chose is kept in two lists of your own, `~/.config/takumi/workspaces` and
`~/.config/takumi/places`, and both files are written whole from them
(`lib/window.sh`).

## Workspace map

`qs -c takumi ipc call core spaces` toggles the map. The Core button opens
it on its own screen. Right-clicking that button or pressing Ctrl+O in the map
uses the compositor’s Overview ([Your work](#your-work)). `shell/Look/Atlas.js` groups live windows
by output workspace, column and row. It draws proportions from tile sizes,
including stacks in tabbed columns. Floats have cards only. The map omits
minimised windows and requires no screenshots.

Typing in the map finds a window (`Atlas.found`; Super+Shift+O opens the map to
type in at once). Each word typed starts a word of the app's name or of the
window's title, accents aside. An app whose name starts with it comes before a
title that holds it. Rows keep only what fits. Enter goes to the marked one, or,
when nothing fits, hands the words to the Palette. Esc clears the words, then
closes. Letters are for finding, so the map's own keys need Ctrl: Ctrl+O the
Overview, Ctrl+M a move; Delete closes the chosen window.

`shell/Core/WorkspaceMap.qml` holds selections by ID. A move preview excludes
the source strip. The outlined app indicates membership only. The compositor
chooses the final position. Confirmation runs
`takumi window act send <window-id> <source-id> <destination-id>`. It checks
the source window, active workspace and destination output before resolving
the destination number. The compositor accepts a number or name, so lookup
and submission are separate operations. A successful command triggers the
notice. Esc backs out without sending an action.

## Your work

`Super+O` is the desktop by what you are doing rather than by app. It is
niri's own overview, four workspaces to a screen (`overview { zoom 0.22 }` in
`defaults.kdl`), so every window in it is live and everything niri does there
still works: a press on a window goes to it, a drag moves it to another
workspace, the wheel and the arrows walk, Enter and Esc close. Over it
`shell/Core/Work.qml` draws the words, on niri's top layer; only its names,
its cards and a headline that leads somewhere take the pointer. The Sky puts
the theme's background at 62 % over the picture meanwhile (`Style.workDim`),
and the capsule stays.

| On it | What it says | From |
|---|---|---|
| The headline | the date, how many workspaces hold something, and the one thing that matters most: what waits for you, else who is at work, else where you are. A press shows that workspace | `Work.lead` |
| A name | the workspace's own (`takumi window name`), else the folder its agent works in, else the apps in it. A press goes there | niri, `agents.json` |
| Under it | "You are here", what its agent is doing and at which step, when it finished and how many files it changed, the time you gave it today | `agents.json`, `work-today.json` |
| **Put the files back** | the agent's last turn turned back (`takumi agent back`), after its own question | [development.md](development.md#agents-watched) |
| **Give it a name** | only where you are, while it has none | `takumi window name` |
| A card on the right | an agent at work: its own steps, done, under way and next; without a list, the last two things it ran or changed. One that asked in its own window: **Answer it** goes there | `agents.json` |
| An amber card | an agent's question for Takumi, with the same answers as in the Core ([approvals.md](approvals.md#an-agents-request)) | the approval card |

A workspace that holds only what you minimised is called Minimised; the empty
one at the end says a window can be dragged there. Workspaces keep niri's
order, so `Super+1` to `9` stay true: what waits is said first by the headline
and in the waiting colour, not moved to the top.

**Where the words stand** is worked out, not measured: niri does not tell a
client where it draws its overview. `shell/Look/Work.js` repeats its
arithmetic (`frame`, `slide`; links in the file), checked against niri 26.04,
and `Style.workZoom` must be the zoom in `defaults.kdl` (`test/window`
compares them). While two fingers slide between workspaces niri says nothing
until they lift, so the words follow then. niri does not say either how far a
strip is scrolled: where it could reach under the names, the ground comes up
behind them.

**The time given today** is counted by app history's recorder, a minute at a
time, in `~/.local/state/takumi/work-today.json`: `{day, m: {"n:<name>" or
"i:<id>@<niri's socket>": minutes}}`. Only today's is kept, it is never backed
up, and it is off and forgotten with app history ([earlier.md](earlier.md)).

While the screen is shared, names, folders and steps are left out and a
question stays in the Core. `takumi switch work off` leaves niri's plain
overview: `overview = "plain"` in `shell.toml`, and `overview.kdl` with its
zoom.

## Window menu

Click the chevron beside the active app in the Core to open its menu.

Right-click an app icon on the strip, or the current app's name in
the Core. The menu names its target at the top. Click that heading to
focus the window, or choose a different window from the same column
under **Open windows**. This also works when the column uses tabs.

When there is room, up to five icons under the heading follow the strip
in order. The outline stays on the window whose menu you opened. Hover
over another icon to read its title, then click to focus it. Floating
windows have round surrounds. The workspace name and window count return
when the pointer leaves the icons.

- **Float** lifts the window off the strip. A floating window offers
  **Back to the strip** and **Fill the screen** or **Back to its size**.
- **Minimise** works for a tiled or floating window. Click the count
  in the Core to restore the last one.
- **Close window** asks the app to close. It can still ask about unsaved work.
- **Move to** opens the map for this window. Choose a destination, then
  **Move here**. **New workspace** is the empty one at the end.

A count such as **+3** shows where more windows lie beyond the visible
icons. Click to reach the nearest one, or right-click to see that end
of the strip and switch to a window by title. Long menus scroll.

## Floating windows

Applications can keep their own title bars, menus and window controls.
The Strip also moves, sizes and puts away tiled windows. A floating window (a dialog, an
app that opens floating, one lifted off the strip with `Super+Ctrl+Up` or
from its menu in the Core) has no strip, so the shell gives the window you
are in a **handle** (`shell/Core/Handle.qml`): a capsule in the surface's
colour, usually in the gap above the window. It goes
under the window when there is no room above. For tall windows it uses the
wider side gap if it fits, then falls back to the inside top edge. The Core's band is never room: the capsule would be drawn over it.

- **The reading**: the app's name and the window's size in logical pixels,
  in mono and dimmer than the name. While the pointer is on a control the
  reading says what that control does instead, and it keeps the width of
  its longest words, so the controls never move under the pointer.
- **Put back on the strip**, then the window's controls at the right,
  the same three every Takumi window has (`Parts/WindowControls.qml`):
  **Minimise**, **Fill the screen** and **Close window**, close last. Each
  is a mark in ink, dim at rest and full under the pointer with the
  hover's fill; none is coloured, since none fails or waits on you. When
  the window fills the screen, fill becomes **Back to its size**.
  Double-click the reading to switch between the two sizes. The capsule
  is the surface's colour alone, with no gradient.
- **Drag the handle** to move the window. A dedicated [IPC connection](https://niri-wm.github.io/niri/IPC.html)
  sends relative movement at most once per frame. While a reply is pending,
  the handle accumulates movement. Release flushes any remaining distance.
  The handle follows the pointer until the reported position catches up,
  with a 120 ms limit if an edge clamps the move. Losing focus cancels the drag.
  Takumi apps use the window system's native title bar drag instead. Hold
  Super and drag anywhere in a window for the [compositor gesture](https://niri-wm.github.io/niri/Gestures.html).

Only the window you are in has one: a click on another floating window
brings its handle. It fades in (140 ms) and out quicker (83 ms), and keeps
the fade with reduced motion; it does not glide to its place, because the
window does not wait for it. It hides while the overview or the Core is
open, or a window is full screen. It takes clicks only on itself. The
buttons run `takumi window act` (hidden): `tile`, `fill` (niri's
`maximize-window-to-edges --id`), `close` and `minimise`. If the motion
socket is down at release, `shift <id> <dx> <dy>` sends the remaining distance.

niri has no minimise of its own. `takumi window act minimise <id>` parks the
window on the empty workspace niri keeps at the end of its screen, without
taking you there, and writes `id home-workspace` in
`$XDG_RUNTIME_DIR/takumi/minimised`. That workspace is not shown as a slot in
the Core at rest (`shell/Core/Rest.qml`); one grey mark, the minimise mark
and a count, stands for every window waiting on that screen, its word above
the capsule names them, and a press runs `takumi window act restore`, which
brings the last one back to its own workspace and into focus (`restore
<id>` brings a given one). Going to a minimised window yourself, or closing
it, takes it off the list. Where the window is comes
from niri's event stream (`Sources/Niri.qml`,
`layout.tile_pos_in_workspace_view`, which niri gives floating windows
only), as its [IPC docs](https://github.com/YaLTeR/niri/wiki/IPC) describe.

## Space between windows

Windows sit 10 px apart (`gaps 10` in `defaults.kdl`). `takumi window gaps off`
(Super+Backspace, or "space between windows" in the Palette) writes `gaps.kdl`,
a `layout { gaps 0 }` that defaults.kdl includes after its own layout block, so
windows meet edge to edge; `on` removes the file. niri merges a layout block
from an include, changing only what it names
([niri: Include](https://github.com/niri-wm/niri/wiki/Configuration:-Include)).

## See-through apps

`takumi window see-through` (Super+Ctrl+Backspace) makes the app of the window
you are in see-through, at 88%, or solid again; with an app id and `on` or
`off` it sets that one. niri gives windows their rules by app id, so the
choice is the app's, every window of it, and it is there after a restart. The
apps are kept in `~/.config/takumi/see-through` and written into
`see-through.kdl` as one rule with niri's `opacity`, which covers the whole
window, its words too
([niri: Window Rules](https://github.com/niri-wm/niri/wiki/Configuration:-Window-Rules)).
With glass on, what shows through is blurred.

## The drop-down terminal

`takumi window drop` (Super+Shift+Return) opens Takumi's terminal
([terminal.md](terminal.md)) in a window titled "Drop-down", which a rule in
`defaults.kdl` floats at the top centre of the screen, 70% wide and half as
tall. The key goes to it when it is open behind other windows, and puts it
away when you are in it. Put away is not closed: its tabs and what runs in
them are there the next time. Where Takumi's terminal cannot open, foot opens
as `takumi-drop`, and that one is closed.

## Hot corners

The pointer at the very top-left corner opens the overview, during a drag
too: niri's own choice, said in `defaults.kdl`. `takumi window corner
top-right` (or `bottom-left`, `bottom-right`, several at once, or `off`)
writes `takumi/corners.kdl`, which replaces that whole (niri replaces
`hot-corners` whole, it does not add to it). The Palette offers each corner
and turning them off.

## Motion

Window moves and resizes ease out over 140 and 160 ms before the global
motion scale. Horizontal scrolling uses a critically damped spring. During a
drag, the pointer must dwell within 20 px of a side for 180 ms to scroll,
or within 32 px of the top or bottom in Overview for 220 ms to change workspace.

Windows open and close with Takumi's own motion: a window rises a few points
into place as it comes up from clear (220 ms, ease-out), and sinks a little as
it fades (160 ms). niri draws both with the custom shaders in `defaults.kdl`,
which define only `open_color` and `close_color`, use only the uniforms niri
documents, and draw nothing outside the window's picture. A shader niri cannot
compile is reported in its log and niri falls back to its own animation.
Turning animations off (`takumi switch motion off`) stills these too. See
[design-language.md](design-language.md).

## Configuration

niri reads `~/.config/niri/config.kdl`. Takumi ships it as four includes:

```
config.kdl                 the seed; includes the four below and nothing else
takumi/defaults.kdl        Takumi's input, layout, animations, rules and binds
takumi/touchpad.kdl        the touchpad on or off, as you switched it
takumi/outputs.kdl         the screens you kept from the Core
takumi/overrides.kdl       yours. Empty on a fresh install. Never overwritten.
```

`defaults.kdl` includes, where each belongs and with `optional=true` (missing
until you choose), the small files the commands write whole: `accessibility.kdl`,
`input.kdl`, `tablet.kdl` ([laptop-keys.md](laptop-keys.md)), `corners.kdl`,
`motion.kdl`, `overview.kdl`, `workspaces.kdl` and `places.kdl`, and the theme's
`niri-theme.kdl` and `niri-glass.kdl` ([look.md](look.md)). Includes are
positional in niri: a later one overrides an earlier setting, and its window
rules land where the include line is.

`takumi settings reset` replaces `config.kdl` and `takumi/defaults.kdl` and
leaves `overrides.kdl` alone. A later block in KDL wins, and `overrides.kdl`
is included last, so any bind or rule you repeat there is yours.

Clicking focuses a window. Keyboard focus changes leave the pointer alone.
To restore hover focus and pointer warping, add this to `takumi/overrides.kdl`:

```kdl
input {
    focus-follows-mouse max-scroll-amount="0%"
    warp-mouse-to-focus
}
```

Input in `defaults.kdl`: keys repeat after 280 ms, 40 a second, with Num Lock
on; a touchpad taps to click, scrolls the way the content moves (as on a Mac
or a Windows laptop), ignores the palm while you type, presses with two
fingers for the right button and three for the middle (`clickfinger`), and
scrolls at half libinput's speed; a mouse moves without acceleration. The
keyboard layout is not set there: niri takes the system's from systemd-localed
(`localectl set-x11-keymap`, which the installer sets), and the login screen
reads the same from `/etc/vconsole.conf`, putting US English first when the
layout cannot type Latin letters (Left Alt + Right Alt switches).

Theme colours (focus ring, borders, shadow) are not in either file. They come
from `~/.local/state/takumi/look/niri-theme.kdl`, rendered by the theme
system, and included from `defaults.kdl`. See
[phase-themes.md](phase-themes.md).

## Why a scrolling compositor

Tiling compositors are powerful and ask you to learn a layout language first.
Takumi wanted a desktop whose model a Mac user understands in one sentence,
and "windows sit on a strip you scroll" is that sentence. niri also ships a
built-in overview, is written in Rust, has a stable KDL config with
`include`, and exposes a JSON IPC (`niri msg --json`) the shell and the
Palette use for window search and focus.

## Bindings cheat sheet

Full list in `config/niri/takumi/defaults.kdl`; this is the shape.

| Keys | Does |
|---|---|
| `Super+Space` | The Core opens into the Palette |
| `Super+I` | The Core opens into Quick settings |
| `Super+Return` | Terminal |
| `Super+B` / `E` | The browser or Files: its open window you were in last, else a new one (`takumi app open --focus`); `Shift` for a new one always |
| `Super+Alt+Escape` | Force quit an app ([harmony-keys.md](harmony-keys.md)) |
| `Super+Alt+.` | Stop every agent, Hands too ([development.md](development.md#stopping-every-agent)) |
| `Super+Alt+=` / `-` / `0` | Zoom in, out, off ([accessibility.md](accessibility.md)) |
| `Super+Q` | Close window |
| `Super+Left/Right` | Focus column left/right |
| `Super+Up/Down` | Focus window in column, then workspace |
| `Super+Shift+Arrows` | Move column / window |
| `Super+R` | Cycle column width |
| `Super+G` | Show the column as tabs, or stacked |
| `Super+[` / `]` | Bring a window into the column, or take it out |
| `Super+M` | Maximize column |
| `Super+O` | Overview |
| `Super+Shift+O` | Workspace map, ready to type in |
| `Super+1..9` | Workspace; `Super+0` the one before |
| `Super+Shift+=` / `-` | The window taller or shorter in its column |
| `Super+Backspace` | Space between windows, or none (`takumi window gaps`) |
| `Super+Shift+Backspace` | The whole screen for the windows: the capsule away, no space between them (`takumi window full`) |
| `Super+Ctrl+Backspace` | This app see-through, or solid (`takumi window see-through`) |
| `Super+Shift+Return` | The drop-down terminal, or away again (`takumi window drop`) |
| `Super+Ctrl+B` | The theme's next picture on the sky; `Shift` the one before (`takumi theme sky`) |
| `Super+Shift+Ctrl+Up/Down` | The workspace to the next or previous screen |
| `Super+Ctrl+=` / `-` | Everything on this screen bigger or smaller (`takumi display scale`) |
| `Super+Tab` | The last window, on any workspace; held, choose one ([Switching windows](#switching-windows)) |
| `Super+Shift+S` | Screenshot a region |
| `Super+L` | Lock |

Note that `Super+C`, `V`, `X`, `Z`, `A`, `S`, `F`, `W`, `T`, `N` are
deliberately *not* compositor bindings. Harmony owns them. See
[harmony-keys.md](harmony-keys.md).
