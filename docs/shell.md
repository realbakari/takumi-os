# The shell

One Quickshell instance, `shell/shell.qml`, started by `takumi-shell.service`
at login through `takumi session desktop`. The launcher points the named
Quickshell configuration at the running system's `/usr/share/takumi/shell`.
It preserves a displaced link or directory under
`~/.config/quickshell/.takumi-before.*/original`. The Qt cache lives under
`$XDG_RUNTIME_DIR/takumi/qml/<commit>` when both are available.
The Core exposes its launch revision through `desktopRevision` over IPC.

It draws three things and nothing else:

- **the Sky**, the background of every screen
- **the Core**, the only object on top of your windows: status at rest, a
  notice for a moment (including messages from apps), the Palette when you ask,
  Quick settings from its status marks and Today from its clock
- **the Lock**

Before login, `shell/greeter.qml` draws the **login screen**: the same Lock
face on the same Sky, run by greetd.

This page is the contract for anyone touching `shell/`. The principles behind
it are in [design-language.md](design-language.md).

## Layout of `shell/`

```
shell.qml             creates the services once and hands them to every screen
Look/Style.qml        every size, alpha and duration; nothing else holds a number
Look/Theme.qml        the colour roles, read from the rendered theme
Look/Icons.js         one stroke icon set, 24 grid, paths only: Hugeicons' free Stroke Rounded shapes (MIT, Look/Icons.LICENSE.md)
Look/Sky.js           the sky painter (the preview paints the same scene)
Look/Rank.js          the Palette's ranking, plain JavaScript that test/logic checks with node
Look/Arc.js           where a minute of the day sits on Today's arc, checked the same way
Look/Work.js          your work over niri's overview: where each workspace is drawn, what it is about, what is said first; checked the same way
Look/Faces.qml        an app's name and icon, wherever one is shown: its own entry's, Takumi's own drawing, or none
Look/Dates.js         a long date without its year, and a day as someone types it in their own language; checked by test/look
Look/Strip.js         the strip's marks in the Core at rest, which ones fit, how the words beside them share what room is left, and where a window can move; checked the same way
Look/Messages.js      Everything today's list: today's messages from this session and the history file, by app, and which three differ enough to show first; checked the same way
Look/Hold.js          whether a press of Super+Space is a tap or the key held to talk, checked by test/companion
Look/Place.js         where a screen dropped on the Display deck's map rests, the rule takumi display arrange at applies, checked by test/display
Sources/Niri.qml      one `niri msg --json event-stream`: workspaces, windows, layouts, focus, screen shares, a config niri could not read
Sources/Poll.qml      battery, volume, network (link, signal, sign-in pages), the modes and what is running (dictation, a timer, remote help) every 10 s, never overlapping
Sources/CoreState.qml where the Core is open, its starting query, and its notices: Takumi's own and the queue of apps' messages
Sources/Notices.qml   the notification server: apps' messages, written to notices.jsonl; do not disturb
Sources/Readings.qml  the readings you keep in the Core at rest, asked at the turn of the minute while there are any
Sources/Carried.qml   the files the Core carries for you, and what happens when they are dropped (files.md)
Sources/Devices.qml   Bluetooth devices, said as they connect and when one runs low (bluetooth.md)
Sources/Switching.qml switching windows with Super+Tab: which are gone through and when the key is let go; Core/Switcher.qml draws it (docs/the-strip.md)
Sources/Companion.qml talking to Takumi: the held key, the Core's ear, the words handed to Intent, the answer said aloud (docs/voice.md)
Sources/Approvals.qml the questions the Core asks (docs/approvals.md); AgentAct.js beside it says an agent's act, and Look/Undo.js whether it can be put back, checked by test/approvals and test/undo
Parts/                Label, Icon, SignalIcon, Emblem, AppIcon (every app's icon, on Takumi's plate), Pressable, Switch (the one on/off), Arrival, Trace (the light along the Core's top edge as it opens),
                      Face (the emblem as the companion's face: its wave, its moods), Shimmer (the light along the edge while Intent thinks),
                      Centred (a sentence in the middle of a page, its lines about as long as each other), Picture (a picture cut to a rounded shape), Shade and EdgeShade (the ground's own soft shade, behind words on a picture and at a list's end);
                      and what every page is worked with, one of each ([below](#what-every-page-is-worked-with)): TypeBox, FindBox, PickBox, Caret, PressArea, Travel, Scroller, Follow, Fades
Hands/                Hands working the computer with you (docs/hands.md): HandsState.qml (a singleton: state.json, draw.json and ask.json watched, the answer and touched files, the idle monitor), Overlay.qml (a layer per screen above everything, taking no input), Drawing.qml (what is drawn at the things themselves), Line.qml, Rule.qml, Pace.qml and Line.js (the one line: where it runs, how it fills, for how long); its row in the Core is Core/HandsFace.qml
Sky/                  Sky.qml (backdrop and interactive day surfaces), SkyCanvas.qml (the painting), Horizon.qml (your day along the line, on an empty workspace; ../Look/Horizon.js places it), Daylight.qml (the clock there instead, on a small screen or when chosen), Screensaver.qml
Core/                 Core.qml, Work.qml (your work, over niri's overview), Rest.qml, Segment.qml, Notice.qml, Voice.qml (the Core talking with you), Open.qml, ResultRow.qml, Providers.qml, Card.qml, Scrim.qml,
                      AppGrid.qml (the app row and the grid of every app), ThemeGrid.qml (visual theme gallery with live phase preview),
                      EmojiGrid.qml (visual emoji grid), KeysSheet.qml (native shortcut cheat sheet), SoundDeck.qml (in-Core
                      PipeWire output/input switcher and per-app stream mixer; SoundName.js gives a device its short name, checked by test/sound), DisplayDeck.qml (the screens' map, dragged to arrange), BatteryHistory.qml (the battery's last day, last sleep, health and charge limit, in Quick settings), Figure.qml (a figure and its unit),
                      NetDeck.qml (in-Core Wi-Fi, VPN and Bluetooth deck), Cockpit.qml (Ask and agents); what those panels share: DeckHead.qml (the first line: the way back, what it is, one or two things to do), DeckButton.qml, DeckLabel.qml (the words over rows), DeckGroup.qml and DeckRow.qml (its rows), DeckScroll.qml (a panel taller than its room), RowRail.qml (the current row's accent rail, the Palette's and the panels'), ListRail.qml (where you are in a list longer than its room),
                      Thread.qml (the steps a conversation has taken, above its row), Fingerprint.qml (a fingertip lit ridge by ridge for its progress lines),
                      WindowMenu.qml (a window's menu, from its mark at rest), RestApp.qml (an app to start, at rest with nothing open), Messages.qml (Everything today),
                      Quick.qml with Tile.qml (a disc switch), Level.qml (and LevelReading.qml, its words) and NowPlaying.qml (Quick settings), Today.qml (with Phase Solar Arc),
                      Zoom.qml (the magnifier docked at the top, docs/accessibility.md),
                      CameraBubble.qml (your camera while recording, and recording yourself, docs/capture.md),
                      SignaturePad.qml (where a signature is drawn for a PDF, docs/documents.md),
                      Farewell.qml (the splash's picture over every screen before Restart, Shut down or Log out, docs/boot.md)
Parts/LockFace.qml    the time, the date, who you are and the line you type your password on, shared by the Lock and the login screen
Parts/FadedLine.qml   that line: its colour, fading out at both ends
Parts/WorldMap.qml    the world with places on it, lines from here to each, and night: Connections and People draw on it (land in Look/Land.js, the sun in Look/Sun.js, names placed by Look/Pins.js)
Parts/Roll.qml        a figure that changes one digit at a time and keeps its width: Connections' counts, the times in People's map; never one that changes every second
Parts/Arrival.qml     the login screen's first moment: the boot splash's picture, then its line travelling to the login screen's own
Lock/Lock.qml         session lock and PAM
lock.qml              isolated standalone session Lock process (launched by `takumi lock`)
greeter.qml           the login screen (greetd, through commands/greeter/main in cage)
setup.qml, Setup/     the setup disc's screens ([setup.md](setup.md))
apps/<name>.qml, apps/<Name>/   each of Takumi's own apps, a window of its own run by `qs -p`; [where-things-live.md](where-things-live.md) has them all
apps/Shared/          what their windows share: AppWindow.qml (the bar and the edges), BarTabs.qml (tabs in the bar), BarMenu.qml (the menu under a button there); apps/Look and apps/Parts are the shell's own, linked
```

## The Core

One capsule per screen, bottom centre (or top centre: [Capsule at the
top](#capsule-at-the-top)), floating one gap from the edge and
reserving its height plus that gap. An open panel takes its final size immediately.
Only the selected panel is visible and interactive. The edge light plays
once on opening, so switching panels never starts another sweep over the
controls. Closing eases back to the capsule in 120 ms, or immediately with
reduced motion.

Quick settings, Today, Sound, Displays, Connections, Workspaces and Ask and agents use
`PanelRefresh.qml` for passive reads. Reopening within 15 seconds shows the
last reading and starts a refresh after 160 ms if the panel is still open.
During continuous switching (visits less than three seconds apart), the
same delay applies even as those readings expire. First visits, explicit
actions and device change signals keep their own timing.

| State | Shows | Size |
|---|---|---|
| **Rest** | emblem · the app you are in and its window's title (a press searches it, the right button opens its window's menu) · with nothing open, "Search" and the five apps you open most from the Palette (the everyday ones until you have opened some; a press opens one; they give way to the window as soon as one opens) · an app icon for each of the strip's columns and floating windows when there are two or more (a press goes there, the middle button closes it, the right button opens its menu) · workspace numbers, or the names you gave, when there is more than one · what is playing · date and time · a one-time code for a minute after it came (a press copies it) · background apps · a conversation still working after the Core was closed (a turning ring, whose it is and what it is doing now; a press opens the Core on it, and the Core's rim stays lit meanwhile) · the screen shared in a call ("Sharing", amber; a press opens the Palette on what it shows and stopping it) · a recording in progress (amber, breathing, with its time; a press stops it) · remote help (a person; amber while someone is connected; a press offers to stop it) · dictation listening (a moving wave; a press stops it) · a running timer (what is left; a press opens Today) · the keyboard layout when there is more than one (a press goes to the next) · the modes you turned on (do not disturb, staying awake, the night light) · on the setup disc, looking around first, a quiet "Install" (a press opens the Palette on "Install Takumi", [iso.md](iso.md)) · network (in words when something is in the way, amber while a sign-in page waits on you) · battery (a steady bolt beside it while charging) · volume · just inside it, while Hands works the computer with you ([hands.md](hands.md)), its pointer mark and words in full ink, still ("Hands · listening"; while it works here, the capsule is its row), a small dim bolt at its fastest pace, then the stop mark, which stops it (a Tab stop wherever the Core holds the keyboard), both kept in the pill while the Core is away · and in the outermost slot, last, the privacy mark while an app records the microphone, takes the camera or captures the screen: its mark in full ink, still, with words, who, what and for how long ("Studio · microphone · 4:12"), and the same pill with the same words at that edge while the Core is tucked or hidden behind a full-screen window; each part shows only with something to say, lights under the pointer and has a word above it. One mark moves at a time: a recording, then dictation, then a conversation working, then a VPN connecting, then the song; the others hold still, and with nothing going on nothing moves, the emblem neither. Amber marks what concerns you and waits on you (the screen seen by others, a recording, a battery at 15% or less, a sign-in page, the microphone muted while an app wants it); red is kept for what failed, and charging is a bolt, not a colour. The battery's number is tabular and its % dimmer than it | as wide as its content, 52 tall |
| **Talking** | the face opened into a wave that follows a voice, and beside it what it heard (quoted) and then its answer, with a line under them: "Let go to send", "Writing it down…", the step Intent is on; a light runs along the edge while Intent thinks ([voice.md](voice.md)). Over the capsule and its notices, under the Palette | as wide as its words, 560 at most, 52 tall |
| **Notice** | an icon, a title, a detail, and a meter, a code to copy or an app's buttons; "3 more" when others wait; at its end what was at rest: what is counted, the song, the time, the privacy mark ([notifications.md](notifications.md)) | as wide as the notice, 52 tall; Takumi's own stay as long as they take to read (1 s and a quarter-second a word, 1.8 to 6 s), 5 s for a message (8 with buttons or a code) |
| **Palette** | results stacked upward (a row fades as it passes the edge), visual Theme Gallery, Emoji Grid, App Grid, Intent's plan, the field | 640 wide, as tall as its content (200 to 500) |
| **Quick settings** | two rows of four disc switches (Wi-Fi, or Network on a computer with no Wi-Fi card that is on a cable, Bluetooth, do not disturb, night light, stay awake, microphone, power mode, Look): a disc takes a faint wash and a hairline of the accent while on (a cable is a fact, so Network on a cable stays unlit) and a ring leaves it when it changes; the switches are there at once, with no wave, because Quick settings opens many times a day; Look names the theme in use by its own title; a press on the disc switches it, a press on its words opens its topic; sound and brightness levels, and with two screens or more but no backlight a Displays door in their place that says how many screens and whether this one is mirrored (Mirror itself is in Displays, so the switches stay two even rows); what is playing (click to focus player), capture tools; in the header four discs of one shape: Everything today (the earlier mark; the bell is Do not disturb's), Ask and agents (its own pulse mark, not the quote mark of Text capture), lock, and the four ways to stop; on a laptop the battery's words open what used it in place of the switches (the last day as a line, time on battery, screen on, percent used, average draw: [power.md](power.md)) | 440 wide, as tall as its content |
| **Today** | the day, the day's arc (the sun's path over the horizon from when dawn starts to when night does, and under it through the night, by the hours in `phase.toml`; the part already travelled in the accent; an orb where the clock is, a disc by day and a ring by night; an hour scale under the horizon, a tick every three hours and a longer one every six, lit up to now), the month in whole weeks (press a date to see what is set for it, with a dot on dates that have a reminder, and "Add reminder"), coming up, what apps said earlier and the way to Everything today | 372 wide, as tall as its content |
| **Everything today** | every message apps sent since midnight, by app, newest first, with the buttons the app still offers, Reply typed in place, and Copy code; with nothing yet, the bell, "Nothing from your apps today", and how many do not disturb held back (or that it is on). An app is named once, with its icon; the message chosen wears the Palette's light and rail; one the app called urgent keeps an amber mark | 440 wide, as tall as its content |
| **Keys** | native themed shortcut cheat sheet (`Super+K` or `Super+Shift+/`) grouped by Core, Strip, Harmony, Apps/Capture and Sound | 680 wide, as tall as its content |
| **Sound** | in-Core PipeWire output/input switcher (with Bluetooth codecs), the output and the microphone in use marked with the Palette's rail and light, each device by its short name (`Core/SoundName.js`: "Speakers", not "MacBook Pro Speakers" cut short; Quick settings' sound level uses the same), live per-app volume sliders, **Test** on the microphone in use (five seconds of it heard as a live level, `takumi audio level --mic`, then let go; never on its own), and media controls | 440 wide, as tall as its content |
| **Displays** | a map of the screens in proportion, each named: drag one and an outline shows where it will rest, then the Core asks "Keep this?" ([display.md](display.md)); Extend or Mirror with two screens; the chosen screen's size, rate and its own brightness (backlight or DDC/CI); scale presets and its refresh rates; Left, Right, Above and Below for the keyboard; each kind of choice on one capsule, the chosen one the current wash with the accent's hairline | 440 wide, as tall as its content |
| **Connections** | Wi-Fi and Bluetooth each under a heading with its own switch (`Parts/Switch.qml`: the accent while on; Space or Enter flips it), the Wi-Fi networks in reach and how strong each is, the one you are on marked with the Palette's rail and light, Share Wi-Fi (a code to scan), the VPN, and the paired Bluetooth devices, each a press to connect or let go | 440 wide, as tall as its content |
| **Ask and agents** | who helps you here and what they did: the assistant in use, in a sentence (or that there is none, and **Set up**); what Ask, Hands and your agents changed today, each with its **Undo** (the same list as on the Horizon, `takumi earlier horizon`), four at most and the rest in Earlier; the coding agents (Claude Code, Codex, OpenCode), each Open or Install on a press through `takumi agent open` in the Core; **Ask something**, and **Connect another assistant** ([intent.md](intent.md)) | 440 wide, as tall as its content |

Rest details:

- **Workspaces** opens the [workspace map](the-strip.md#workspace-map).
  Two to four workspaces also get individual shortcuts (two in compact mode).
  The current one uses the accent. Among these shortcuts only
  the one you are on, those with windows and those you named show. The
  accent jumps when you change workspace (`Super+number` does it many times
  an hour, so nothing fades); only a press gives. Rest the pointer on one for
  its word: its name or number and what it holds ("Work · 3 windows",
  "Workspace 3 · nothing open", `Look/Strip.js`). A named one
  shows its name in a capsule up to 86 scaled pixels wide (`takumi window name`,
  [the-strip.md](the-strip.md)). Click one to go, or turn the wheel over them
  to go up and down.
- **The strip's marks** (`Look/Strip.js`): when the workspace holds two or
  more columns or floating windows, a 32 px slot per mark, left to right, holding its app's
  icon on a 26 px plate, found as the Palette's app grid finds it (Takumi's own
  drawing, the icon the app's `.desktop` file names, an icon named like the
  app; else the app's first letter). An app with no `.desktop` file is named by the last part of its id, capitalised, never the id itself: `org.mozilla.firefox` is Firefox, its mark F. A column is named by the window niri
  shows for it. Windows floating over the strip follow, after a hairline. The
  current window has a short accent line and a wash (`fillCurrent`).
  Other icons step back to 0.72. Focus moves many times an
  hour, so the wash jumps and nothing animates. A window niri still names as
  current after it closed (its `WorkspaceActiveWindowChanged` can come on its
  own) is never marked or named. Up to seven marks fit around the current
  one. Below 1040 scaled pixels the Core keeps three, hides the window title
  and date, and offers three starter apps. Press a count at either end to
  reach the nearest hidden window or right-click to choose from that side. Click a mark to go to its window, middle-click
  to close it, turn the wheel over the marks to slide along the strip. The
  right button opens the window's menu (`Core/WindowMenu.qml`) above its
  mark. Press the chevron beside the app name or right-click the name for
  the current window, even in a single column. The menu lists other windows
  in the column, **Minimise**, **Fill the screen** for floating windows,
  **Close window**, **Float** or **Back to the strip** (each
  with its quicker way beside it: `Super+Q` and `Super+Ctrl+↑` when it is the
  window you are in, since those keys act on that one, else "Middle click"), and
  **Move to** for a preview of other workspaces on this screen. It grows from its mark (0.96 to
  1, 167 ms) and fades; it closes on a choice, a second right press, a press
  on another mark, the window closing, anything else taking the capsule, or
  0.7 s after the pointer leaves it and its mark: the Core at rest never takes
  the keyboard from your window, so it has no Esc. Switching calls niri's `focus-window`. Other choices use
  `takumi window act` (hidden; niri's `close-window --id`,
  `move-window-to-floating`/`-tiling --id`, and `move-window-to-workspace
  --window-id … --focus false` after `focus-window`, since niri reads a
  workspace's number on the screen in use). A move says where the window went.
  A floating window's own handle is in [the-strip.md](the-strip.md#floating-windows).
- **Apps to start** (`Core/RestApp.qml`, `Strip.favourites`): with nothing
  open on the workspace, five slots after "Search", each an app's icon at the
  strip's size and stepped back like a window you are not in; under the
  pointer it is whole and its word says "Open Firefox". They are the apps you
  opened most from the Palette (its record,
  `~/.local/state/takumi/palette/history`, read again each time the workspace
  empties), then the everyday ones, only apps this computer has. Opening one
  here counts too. There is no dock: they are there only while nothing else
  is, and give way to the window's name and the strip's marks.
- **Coding agents** (`agents.json`, [development.md](development.md#coding-agents)):
  one 10 px ring each, grey while it works, faint when its turn is done,
  filled in the waiting colour when it asked you something. An agent you let
  run a command without asking holds a wedge of full ink inside its ring,
  whole for the rest of its turn, or only the time left for "Until tonight",
  drawn from the top and clockwise so it drains like a timer (a minute's
  tick, only while one has a time). Its word says what it may run and until
  when.
- **Numbers** are measured against their widest value ("100%") so the
  capsule never shifts as they change.
- When the focused column fills the strip (maximized or fullscreen), the
  Core slides past its edge and gives its space back. Over your work
  (`Super+O`, [the-strip.md](the-strip.md#your-work)) it stays, whatever
  window is in front, without taking room back; niri's plain overview hides
  it and keeps the layout. Hidden, it clears its input and
  blur regions immediately. The blur follows the moving capsule on return.

Notices replace popups and the on-screen display. Any command can send one:

```bash
takumi notice vol Volume "" 40
takumi notice sun Theme ember
```

Volume, brightness, theme, phase and the toggles already do. A notice shows
on the focused screen and never interrupts an open Core. A fifth argument
holds it longer, for something worth reading: `takumi notice restart "Update
undone" "…" -1 10`. `--open <file, link or window:<id>>` before the
icon makes a press open it, or bring that niri window forward (an agent
waiting for you: [development.md](development.md#agents-report-back)).

**Messages from apps.** The shell is the desktop's notification server. A
message widens the Core with the app's own icon, the summary and the first
line of the body, for five seconds, eight when it carries the app's own
buttons (up to three, at the right end). Others wait behind it, newest
first, and "3 more" brings the next; several from one app are one notice
with their number on the icon. An urgent message stays until you put it
away. A press runs the app's default action, the right button puts the
notice away, `Super+Shift+Space` acts on it from the keyboard (or copies its
one-time code), `Super+Alt+Page Down` and `Page Up` go back and forth
through the ones waiting, and `Super+Escape` puts every notice away. Links in
a message open in the browser. Takumi's own
notices show over messages, which come back after them, and nothing counts
down while the Core is open or the pointer rests on it. While do not
disturb is on (`takumi switch dnd`) messages are counted instead of shown,
urgent ones aside, and turning it off says how many came in. While the
focused window is full screen, or while you share the screen in a call,
messages wait instead and come in after; urgent ones and Takumi's own notices
still show. When niri cannot read its settings (a mistake in a file of yours)
and keeps the ones before, the Core says once that previous settings were retained.
For details use `niri validate` (niri's own banner for it is off: `config-notification`). When
one of your apps crashes, the Core says so, with See why and Copy details;
when the memory ran out and the system closed it, the Core says that
instead. See [notifications.md](notifications.md).

**The status marks are one door.** The modes, the network, the battery and
the speaker together open Quick settings, and the wheel over them turns the
sound up or down. The network mark is Wi-Fi with one to three arcs lit by
signal, a socket on a cable, or Wi-Fi struck through with no network, and it
takes the accent when a sign-in page or a broken network stands in the way
([wifi.md](wifi.md)). A mode you turned on shows a quiet mark while it lasts:
a struck bell for do not disturb, a cup while staying awake, a crescent for
the night light. The clock opens Today; the power key opens the Palette on
"power". The same works from anywhere, and `Super+I` opens Quick settings:

```bash
qs -c takumi ipc --any-display call core quick
qs -c takumi ipc --any-display call core today
qs -c takumi ipc --any-display call core keys
qs -c takumi ipc --any-display call core sound
qs -c takumi ipc --any-display call core display
qs -c takumi ipc --any-display call core network
qs -c takumi ipc --any-display call core cockpit
qs -c takumi ipc --any-display call core messages
qs -c takumi ipc --any-display call core search power
```

**A word under the pointer.** Rest the pointer on a part of the Core for
160 ms and a word appears above it: what it is and what it holds ("Wired ·
Sound 40%", "Sunday 8 November 2026", a tray app's own title). Moving along
the Core moves the label and highlight directly to the next target.
App icons lift in 67 ms when motion and graphics acceleration are available.
During screen sharing, the Dock and its window menu omit document titles. The label keeps
its last text and position while fading out. The word sits outside the
Core's input mask, so it never takes a click. Screen readers get the same
words: every part, switch, level and row has an accessible name and role.

Open details:

- Results stack upward from the field, best match nearest your hands. A Settings directory keeps all topics together. Up
  moves away from the field, Down towards it.
- The empty Palette holds a row of app tiles above the field: the four you
  open most, then **Settings** and **All apps**. Down from the nearest row
  reaches it, Left and Right move along it. Over it, what you can pick up
  again and today's last messages. Typing `apps` shows every app as a grid of
  icons (`AppGrid.qml`, [palette.md](palette.md)).
- Each row has an icon (the app's own icon for apps and windows, a 16:9
  `sample.png` thumbnail for shipped themes or a 4-bar swatch fallback, a
  stroke icon on a subtle tile, or Wi-Fi signal bars), the title with the matched text
  lit, "Asks first" for anything above risk tier 0, the kind, and, while Alt
  is held, its Alt+number. While you browse (nothing typed) a row is its
  title and, dimmer after it, what it is about, 38 px; with a search its subtitle comes back under it, 44 px,
  where it tells results apart. A row that is armed, working or failed always
  says so.
- Selection is one even wash, 10% of the accent, and a 2 px rail. It never changes the text colour.
- With preview enabled (off by default), for three or more words Intent's plan appears above the
  field after a 600 ms pause: the exact `takumi` lines it would run
  (`takumi intent --plan`). "Assistant preview while you type"
  (`takumi intent preview off`, which writes `intent_preview = false` in
  `~/.config/takumi/shell.toml`) turns that off, for example when you would
  rather nothing you type leaves the computer until you ask.
- Rows read in plain words. A command can carry `title=`, `words=` (search
  words: "shutdown turn off"), `glyph=` (its stroke icon) and
  `interactive=yes` in its metadata (see [commands.md](commands.md)).
  Commands that need an argument are reached through their own rows (a theme
  row, not "takumi theme set"), and internal ones never show.
- **Nothing asks in a terminal unless it must.** A row above risk tier 0 asks
  in place: the first Enter arms it ("Press Enter again to shut down", in
  amber, because it now waits on you), the second runs it, and moving away disarms it. A row that makes a
  big change (risk 2: formatting a drive, erasing settings, replacing the
  system) is armed the same way, but Enter a second time does nothing: only
  Shift+Enter, or a press on the row itself, runs it, because Enter twice is
  a reflex and the default key must never be the one that destroys. Only commands
  marked `interactive=yes` (an update, installing software) open a terminal,
  because they ask questions or need your password.
- Enter runs the selected row. Enter with no rows does nothing. Ctrl+Enter
  runs and stays open. Esc clears, then closes. Super+1..9 belongs to
  niri's workspaces, so rows use Alt+1..9.
- **A conversation happens in the Core.** A row marked `converse` runs its
  command inside the Core with `TAKUMI_CORE=1`. The command speaks one line
  at a time (`lib/core.sh`): `ask`, `secret` and `confirm` put a question in
  a second field (a lock in place of the emblem for a secret, Show at the
  right end, "Enter for yes, Esc for no" for a confirm); `decide`, which a command asks
  for the one question that destroys or replaces something ("Erase …?",
  "Go back to …?"), is a question with no default: Enter alone shakes
  the field and nothing else, Shift+Enter goes ahead, Esc keeps things as
  they are; `note` is shown
  under the row while it works; `wrong` shakes the field, outlines it red and
  empties it; `done` closes the Core and says the text as a notice;
  `began <kind> <epoch>` (`core_began`), said before `done`, names what was
  started and when it ends: for a timer the Core closes straight onto its mark
  at rest, lit, with the `done` words above it for as long as they take to
  read, unless the mark could not be seen there (the Core tucked or behind a
  window that fills the screen, a message waiting, a sooner timer in its
  place), when they are a notice as ever;
  `progress <counted> <of> <words>` (`core_progress`; `of` is 0 when not
  known) counts tries: the Core grows a fingertip above the row
  (`Core/Fingerprint.qml`, the one command that sends it is
  `takumi security fingerprint on`), lights a ridge in the accent for each
  try counted, from the core outward, and shows "3 of 8" under it; the words
  go under the row and the field's sweep stops, so the drawing is what moves.
  The same count again before it is complete is a try that did not count:
  the drawing shakes once (not with reduced motion), never red. A
  conversation that drew progress and ends well stays open with every ridge
  lit, its `done` words under the row and **Lock and try it** under the
  drawing; Enter does the same, Esc closes. The answer
  leaves the field the moment Enter sends it, so a secret is never on screen
  while the command works. Typed text never reaches the providers. Esc with an
  empty field stops the command; Esc while it works closes the Core and lets
  it finish, and a notice says how it ended.
- A question is always readable in full: the conversation's row wraps its
  words onto up to four lines and the Core grows to fit. A question that has
  just appeared ignores Enter for 600 ms, so the Enter that started the
  command, pressed twice, cannot also answer it. Answering "no" is a choice,
  not a failure: if the command then stops, its last words stay in the
  ordinary colour and Enter starts it again.
- **A card shows one thing in place of the rows**: a code to scan beside a
  title, a line of detail and a secret shown as dots until Enter or a press on them. The first
  card shares the Wi-Fi network you are on (`takumi wifi share --card`).

![Quick settings](screens/quick.jpg)

Quick settings details:

- The switches show what `takumi switch state` says (one JSON line): when it
  opens, every 3 s while it is open, and 1.2 s after a press. A press shows
  its result at once, and a read that started before the press is dropped.
- A press switches a tile by running the same command a Palette row runs
  (`takumi switch wifi`, `takumi power awake 60`, `takumi power profile`…).
  A tile's icon stands bare on its disc's fill, with no outline; on, the disc takes a faint wash and a hairline
  of the accent and its icon the accent, and the words under it stay grey,
  so several switches on are not a row of solid colour. Names are regular
  weight, not bold. The open Core itself does not glow: its accent glow and
  lit rim are kept for when something matters (it asks for your password,
  says something, hears you, or a command works for you), and opening it is
  your own doing; open, it only lifts higher off the windows. Armed,
  one of the four ways to stop says "Press again" in amber. The arrow at a tile's end (shown only while the pointer or the keyboard is on the tile, beside a name that stays centred under its disc),
  or the right button, opens the Palette on its
  topic: "wifi", "bluetooth", "night light", "power". Power mode steps
  through the modes the computer has.
- A switch that cannot work here (no Bluetooth service, no power profiles)
  says "Not available" and greys out.
- The sound level drags, clicks, wheels and steps with the arrow keys; its
  icon mutes. In Quick settings and the Sound and Display decks, the scale runs
  from zero to 100 between the label and the fixed-width reading. Clicking the label
  or the percentage leaves the level alone. Home and End jump to the limits.
  Quick settings aligns the two tracks even when the sound output changes or
  mutes. The arrows beside them open Sound and Displays. Switch names sit
  under their discs, with room for the arrow when a name fills its column.
  Brightness shows only with a backlight: external monitors answer
  too slowly over DDC/CI to follow a drag here, so each has its own level in
  the Display deck, and they keep their keys and the Palette's display rows
  ([display.md](display.md)).
- While a player has a song (MPRIS), a card under the levels shows its cover,
  the song, who made it and the player, with back, play or pause and next,
  and a hairline along its bottom for how far along it is (`NowPlaying.qml`).
- The power button turns the switches into Sleep, Restart, Shut down and Log
  out; the three that close your apps ask for a second press. Alt held turns
  Restart into a restart into the firmware's settings where the computer offers one ([power.md](power.md)).
- Tab moves between switches and levels, Space or Enter switches, Right opens
  a switch's topic, Esc closes. Typing anything opens the Palette with what
  you typed.

![Today](screens/today.jpg)

Today details:

- The month starts on your locale's first day, today in the accent, the ISO
  week beside the date. The arrows, Page Up and Page Down or the wheel page
  through months; Home or the Today button comes back.
- Under it, the last three different messages apps sent today, newest first, also from before the desktop last started
  (`Sources/Notices.qml` keeps fifty; every one is also in
  `~/.local/state/takumi/notices.jsonl`). **Everything today** beside them,
  Enter or Down opens the Core's Everything today shape on all of them.

Everything today details (`Core/Messages.qml`, `Look/Messages.js`):

- Every message since midnight: this session's from `Notices.qml`, and what
  `notices.jsonl` holds from before it. Grouped by app, the app that spoke
  last first, each app's messages newest first, under a heading with the
  app's icon, its name and how many.
- A row is the message's title, its body (two lines), and its time. The
  chosen row has the Palette's wash and 2 px accent rail; it jumps, it does
  not travel, since moving through a list is done often.
- A message the app still holds keeps its buttons: **Reply** when the app
  takes an answer typed in place (an `inline-reply` action), up to three of
  its own, and **Copy code** for a one-time code, for ten minutes
  (`Style.codeKeep`). The code itself lives only in memory and is never
  drawn: the list shows it as dots. What was done shows under the message
  ("Replied", "Mark as read", "Code copied").
- Up and Down choose a message, Left and Right (or Tab) a button, Enter
  presses it, or with none chosen does what a click does: the app's default
  action, else the app itself (by its `.desktop` file). Ctrl+C copies the
  code. Reply opens a line under the message; Enter sends (not within
  `Style.answerGuard` of opening it, so a doubled Enter sends nothing), Esc
  closes the line. Esc goes back to Today. Typing anything else opens the
  Palette.
- 440 wide, as tall as its content up to the room it has; it scrolls.

Surfaces: the Core's surface sits on the overlay layer, is as tall as its
tallest open shape (`coreSurface`) and never taller than the screen less a gap
at each end, is transparent, and is masked to the
capsule, so clicks elsewhere reach your windows. A panel that needs more than
that (a small or closely scaled screen, larger text, many devices) keeps its
first line in place and scrolls the rest (`Core/DeckScroll.qml`): by the wheel,
two fingers or one, the arrows, and Page Up and Page Down. Its exclusive zone is the rest height plus one gap. While open
it takes exclusive keyboard focus, and a separate full-screen scrim on the
top layer dims the windows and closes the Core on click. The shadow is drawn
by the shell, so niri's layer shadows are off for `takumi-*` namespaces.

### Readings you keep

Three readings at most stand in the Core at rest, beside the time, and only
those you chose (`takumi core keep`, or "capsule" in the Palette):

| Reading | Shows | A press opens |
|---|---|---|
| `weather` | the temperature now | Today |
| a city | its time | Today |
| `next` | when the next thing on is, or its day | Today |
| `headphones` | the lowest battery of what is connected | quick settings |
| `claude`, `codex` | what is left of the limit with the least left | the Workshop |

- They are keys on one line of `shell.toml`, `readings = [...]`. `lib/readings.sh`
  works each out and `Sources/Readings.qml` asks at the turn of the minute, and
  not at all while none is kept. A city's time comes from the Core's own clock.
- Each keeps the width of the widest figure of its kind, so nothing moves as it
  changes. One with nothing to say takes no place. The words above it are the
  whole of it, with its age when that is more than a minute.
- On a narrow screen a kept reading outlasts the date and the song. The last one
  gives way first.
- While the screen is shared, `next` says when, not what.
- The weather stays off until you say yes to it, here as in Today.
- The right button opens the Palette at "Let go", with a row for each.

### The whole screen for the windows

`takumi window full` (Super+Shift+Backspace, or the Palette's **Whole screen
for the windows**) writes `core_tucked = true` in `shell.toml`: the Core slides
out of sight and keeps no room (`Style.coreTucked`, the same way it hides over
a window that fills the strip), and comes back only while it has something to
say or when Super+Space opens it. It also takes the space between windows away
(`gaps.kdl`, as `takumi window gaps off` does). Again, or `off`, gives both
back.

### Capsule at the top

`takumi switch capsule top` (the Palette's **Capsule at the top**; `bottom`
puts it back, and no word switches over) writes `core_place = "top"` in
`~/.config/takumi/shell.toml`, and the shell, which watches that file, moves
the Core at once (`Style.coreTop`). The bottom is where it starts: no line, or
`core_place = "bottom"`. It is not a Quick settings switch: Quick settings
holds what changes many times a day, and where the capsule rests is chosen
once.

At the top everything is the same Core turned to face down the screen:

- The surface anchors to the top edge and its exclusive zone (the rest height
  plus one gap) is kept there, so niri lays the windows out under the capsule
  instead of over it. Hidden behind a window that fills the strip, it slides
  up past the edge.
- Every shape (Quick settings, Today, Everything today, the decks, Keys, a
  notice, the companion's words, a password asked for) holds to the capsule's
  top edge while it grows, so it opens downward.
- The Palette's field leads at the top and the rows run downward from it, best
  match nearest the field; a group's name comes before its rows, so it still
  sits over them. Up and Down keep their meaning: Down goes away from the
  field, Up towards it, and from the nearest row Up reaches the row of apps,
  which sits between the field and the rows. Intent's plan and a card go
  under the field; the grids of apps, themes and emoji keep their headings and
  arrows as drawn, under the field. A conversation keeps its row last, under
  the steps it took, so it still reads down into what it is doing now. Rows
  and tiles come in from the field's side (down a few points instead of up).
- The light that runs as it opens (`Parts/Trace.qml`, `below`) runs along the
  bottom edge, the one that faces the screen, and spills upward into the glass.
  The rim's highlight and the shadow stay where light from above puts them.
- The word under the pointer and a window's menu open under the capsule, the
  menu growing down from its mark (`WindowMenu.qml`, `below`).
- The hot corner stays niri's, at the top left; the capsule is centred, so the
  two never meet. Zoom docks at the top too: both keep their room there, and
  niri stacks the zones in the order the two surfaces came.

## The Sky

On each empty workspace the Sky draws your day along its line: the Horizon
([earlier.md](earlier.md#the-horizon)). It is not drawn where there is too
little room for it (`wide` in `Sky.qml`) or after `takumi switch horizon off`;
Daylight is there instead. The compositor keeps the wallpaper (`takumi-sky`)
in its stationary backdrop, which receives no pointer events. Horizon and
Daylight share a separate surface (`takumi-day`) below app windows. It never
takes keyboard focus and drops its input region as soon as the day hides.

Daylight shows the date (the weekday, day and month as
the person's language writes them: its long date without the year,
`Look/Dates.js`, which the screensaver uses too), the current phase's sun or moon
and local time. Behind it the theme's background fades softly out from the
reading: deep over a picture, only a breath over the painted sky, where a
stronger wash read as a smudge. The line below spans midnight to midnight, with half-hour ticks
and longer marks every six hours. Click the clock to open Today on that screen. Click its time scale to open Earlier at a specific minute.
The reading fades away while the Core is open, when a window arrives or when
the Core is tucked. It also hides where there is too little space. Reduced motion
keeps the fade and removes the slide. The lock screen has its own clock.

When a theme ships image artwork in `skies/`, the shell renders
`look/sky` (or `Theme.previewWallpaper` while previewing a theme in
the Palette) over each screen. Otherwise `shell/Look/Sky.js` paints a
deterministic scene from `Theme.name`, the rendered palette (core roles plus
`red`, `yellow`, `green`, `cyan`, `blue`, `magenta`), light/dark luminance and
the clock across six landscape motifs:

- a two-stop sky and horizon bloom seeded from the surface, background and
  secondary palette accents
- a disc or subtle eclipse in the accent (or ringed orb on orbital scenes)
  that rises at the left at dawn, crosses, and sinks behind the horizon at
  dusk; at night on dark themes, a crescent among stars and soft aurora rays
- a theme-seeded foreground/midground horizon (monoliths on the shore, layered
  alpine ridges, topographic wave planes, coastal piers, mist-draped bamboo or
  stratified dunes)
- a framing vignette calibrated separately for light and dark themes

It follows `~/.config/takumi/phase.toml`. A pinned phase puts the disc at a
fixed point for that phase. A new phase or a preview crossfades over 1.5 s: the
previous sky or image is captured, held on top, and faded once the next one is
ready. Choosing a theme opens instead: the captured scene parts along its
horizon (where `Sky.js` painted it, `horizon()`; three fifths down for a
picture), its two halves drawing away up and down over about a second with a
line of the new accent and its glow on each edge, the new sky underneath, and
the Core's light runs in the new colour at the same moment. Choosing the theme
you were previewing ends the preview at once and plays the same opening over
it. With reduced motion every change is instant. The disc moves on its own
every five minutes. Behind your windows nothing in the sky moves. On the
screensaver, the Lock and the login screen, where the sky is what you look at
and does not stay long, a few stars twinkle at night on a dark theme; not with
reduced motion, when drawing on the CPU, or while the computer runs on its
battery (as `Sources/Poll.qml` reads it, so the Sky starts no process of its
own).

## The login screen

`greetd` runs `takumi greeter` as the greeter user: cage (a one-window
compositor) showing `shell/greeter.qml`, which is the Lock face on the Sky
for the people who use the computer: every account with a home in `/home`
that can log in, in the order `/etc/passwd` keeps them. The first is asked
for; with more than one, each waits by the name its account gives at the
bottom right, the one asked for chosen, and a press asks for that one
instead (greetd's session for the last is cancelled first). A good password
starts the session with `takumi session start`.

The greeter cannot read your home, so whenever your theme changes,
`takumi theme apply` keeps a copy of its four phase palettes, any per-phase or
default `background` image, and your phase clock in `/var/lib/takumi/greeter/`
(writable by the wheel group). The login screen wears your theme and wallpaper
at the right phase. It reads as your desktop does, too: your clock (12 or 24
hours, and its face), your text size and Reduce Motion are copied there as you
change them (`lib/greeter.sh`), those lines and nothing else of your settings,
because anyone can read that folder before you log in. The installer turns greetd on only when no other login
manager is enabled.

The first login screen since the computer started opens on the boot splash's
picture, drawn where plymouth draws it. The mark goes out, the sky comes up,
and the line, the one thing that moves, travels to its place on the login
screen; the time, the date and the name follow (`Parts/Arrival.qml`, [boot.md](boot.md)).
After a logout it only fades in. Restart and Shut down go the other way: the
splash's night fades over the screen with its mark and line, holds a moment,
and then logind is asked, so the splash that shutting down shows is the same
picture. If logind says no, the night lifts and under the line it says "This computer
could not restart" (or shut down). The desktop leaves the same way: Restart,
Shut down and Log out, from the Palette or Quick settings, close the apps and
then call `core farewell <restart|off|logout>`, and `Core/Farewell.qml` brings the same picture, with "Restarting", "Shutting down" or "Logging out" on its line,
over every screen; `core stay` lifts it and the Core says what logind said.
The sky is painted
behind that first picture, so it comes as soon as the window does, and the
login screen's compiled QML and shaders are kept in `/var/cache/takumi/greeter`.
Its messages go to the journal (`journalctl -t takumi-greeter`).

The login screen also counts as "reached a usable screen" for a room on its
first start (see [atomic-rooms.md](atomic-rooms.md)).

## The Lock

`takumi lock` (Super+L) launches the isolated standalone session lock process
(`shell/lock.qml`, decoupled from the Sky/Core shell so a shell restart or crash
can never strand `ext-session-lock`), falling back to the running shell's IPC
lock and then `swaylock`. It returns once the Lock is up on every screen, and
a second lock while one is up does nothing. Untouched for a minute, the Lock
turns the screens off (docs/power.md). The Lock face (`Parts/LockFace.qml`) shows the time at up to 150 px,
the date, a 68 px circular profile picture (from `~/.config/takumi/avatar`,
`~/.face`, `/var/lib/AccountsService/icons/<user>`, or `/var/lib/takumi/greeter/avatar-<user>` on the login screen,
falling back to a frosted-glass initial monogram when none is set via
`takumi settings avatar`), the name the account gives (its login when it gives none), and one line to type your password on. There is no box: the line is in the accent while it waits for you, with
"Password" standing on it until you type, and while the password is checked a light runs along it. A wrong try
reddens the line alone. Tab goes from the password to the buttons (Restart and Shut down on the login screen, the
keyboard layout, play) and back, each ringed while it has the focus. The face keeps off the painted sky's
lines: the time and date sit centred in the sky above the ridges, and
the picture, the name and the line stand on the ground just under the horizon
(`SkyCanvas.groundY` and `ridgeTop`), never across it. A theme's own picture
has its horizon where its `theme.toml` says; the login screen knows it from
one of yours by the mark `own` beside its copy. A picture of yours has none
that is known, so over it, and on a screen too short for the split,
they sit as one centred column. The whole face is drawn one and a half times as large on a screen of 1000
lines, and twice from 1400, in the start screen's own steps, so the line keeps its length. Over a photo the theme background fades out
from behind the clock and the line to keep the text legible, and the connection and the battery stand on glass. A screen smaller than 480 by 600 (a VM's
window before it is made full screen) gets the whole face drawn smaller
(`LockFace.fit`), never one part over another. Once something is typed the line
shows an arrow at its end, which does what Enter does. Left of where the arrow
comes, an eye shows the password in letters, and hides it again (a press, or
"Show password" to a screen reader); it never moves, and the letters go back to
dots after each try and on Esc. At the top left is how the
computer is connected (Wi-Fi, Wired or Offline, "no internet", the VPN; the dot is grey, amber when
something waits on you). Typing
goes straight to the line.
When what you type comes out in capitals without Shift, "Caps Lock is on" stands under the line, in amber: it waits on you. Along
the bottom has play and pause without media titles or artists. The VPN name stays private. At the right is the keyboard layout (when there is more
than one; a press goes to the next, so the password goes in the layout it was made in) and the battery ("82% · charging").
PAM checks it through `/etc/pam.d/takumi-lock` (the `login` stack). A wrong
password shakes the line and turns it red, the one red on the screen, and the reason ("Wrong
password. Try again") stands under it in ink. With reduced motion nothing
shakes. Each typed character adds a dot at once, with no animation.

The login screen adds **Restart** and **Shut down** at the bottom left
(`canStop` on the face): nobody is logged in, so nothing is open to lose, and
logind lets the person at the screen stop the computer without a password.

If the shell dies while locked, niri keeps the session locked. Switch to a
TTY, run `systemctl --user restart takumi-shell`, then lock again from the
session to get the line back. `takumi lock` falls back to `swaylock` when the
shell is not answering.

## Scale

`Style.space(px)` is the only way to size anything. It multiplies by the font
scale (`font_size / 13` from `~/.config/takumi/shell.toml`) and rounds, so a
larger text size gives the controls more room too. The clock's file and
this one are read before a window's first frame (`blockLoading`, and `text()`
asked for at once), so nothing opens in the default size and then jumps.
Shared labels use slightly
tighter spacing for body text and wider spacing for small labels. The clock
uses light numerals with its own spacing and a separate AM or PM mark.

Takumi applications share the themed title bar and resize handles in
`apps/Shared/AppWindow.qml`. Drag the bar to move, double-click to
maximise or restore, or use the controls at the right. Minimise targets
the focused window only after checking its process. Close routes through
each application's existing hide and cleanup handlers. The bar is the page's
header, 46 px tall, and a page never prints its name again below it: the bar
says the page's name or where it is (`heading`), a dim line of what it shows
now (`sentence`, "12 items · 182 KB"; red, `sentenceFailed`, when it says
something failed, as Calculator's "Could not copy"), and at its right the page's own
actions (`actions`: Refresh, Hold, Health report, New note), flat, 12 px before the
window's controls; what is done now and then waits in a menu under one of them
(`Shared/BarMenu.qml`). A page with tabs gives the whole band to them (`toolbar`):
Ask, Calendar, Clock, Phone and Vault, whose tabs (`Shared/BarTabs.qml`, a word
each and a small count when something is new) are one Tab
stop that Left and Right move through. A window is never narrower than its
bar needs (`barNeeds`): its tabs, or up to 120 px of its name beside its
actions, then the controls. Bar actions are Tab stops with the focus ring
(Pressable's `keyboard`). Other clients keep their own window decorations.

A page's words stand on one edge, 28 px from the window's
(`Style.stepRegionWide`); a row's light and its focus ring reach 8 px past
them. What scrolls runs to the window's bottom edge and comes to rest 28 px
above it; where it goes on past its room, its end fades into the page's ground
(`Parts/Fades.qml`), only while there is more there. The smallest common
laptop screen, 1366 by 768, opens an app 896 px wide, so its page is 840: the
full layout is drawn to fit there, and the narrow one is for a window someone
made narrow. Only the Audio Deck still folds to its narrow one at that width,
with everything in it.

A window never asks for more than the screen has beside the bar (`mostWide` and
`mostHigh` in `AppWindow.qml`), however large the text: at the largest, a
1366 by 768 laptop leaves an app 651 px of height. So no page may count on its
own least size; one that needs more moves (`Parts/Scroller.qml`).

Native windows sit on the theme's plain background, with no wash or glint
of their own: the accent marks what is selected or the one thing to do, and
niri's edge marks the window you are in. Sketch keeps its drawing paper.

`Parts/AppAction.qml` gives Ask, Calendar, Focus, People, Health, Phone,
Move In and Studio one button. Every text button has the same corner,
`Style.buttonRadius` (10): capsules are the Core's alone, and inside the Core every button is one (Quick settings, the panels' segmented choices and buttons, an approval's answers, Cancel and Show); rows keep their row corner. Primary buttons
use a semibold label on the accent, in `Theme.accentInk`. Secondary actions
use regular text and a single fine border. A button that takes something
away (`danger`) has red words (`Theme.dangerText`, fitted to read) and a red
hairline; it is filled red, with `primary`, only for a final act that cannot
be undone. Keyboard focus everywhere is `Parts/FocusRing.qml`: 2 px of the
accent, 2 px outside the control, its corners grown by the gap, as niri rings
the focused window. Groups in the Files
toolbar share a tinted background and use the accent for selection.
Tab reaches each enabled action. Space, Return and keypad Enter activate
it on release. Auto-repeat, focus loss and disabling cancel further input.
Whatever a press does, the keyboard does too: a control is a Tab stop
(`keyboard: true` on a `Pressable`), or the line it opens on says which keys do
the same (`// keys: the arrows, then Enter`), and `test/ui-rules.py` finds one
that does neither.
Headings use `Style.headingTracking` multiplied by the chosen type size.
Keep the size independent of the Text item's grouped font binding.

### What every page is worked with

One part for each thing a hand does, so it is learned once and works the same
in every window. `test/parts` drives them with a simulated finger, mouse and
keys, and `test/ui-rules.py` (part of `test/qml`) finds a page that brings its
own.

- **Moving a page** (`Parts/Travel.qml`; `Parts/Scroller.qml` is a whole page
  on it): the wheel, two fingers on the touchpad, or one finger on the screen.
  Under a finger the page follows, runs on as fast as it was let go, slows, and
  stops at its ends or at once under the next touch; with Reduce Motion it stops
  with the finger. A press on something inside still lands.
- **Seeing what has the keys** (`Parts/Follow.qml`): what Tab reaches comes
  into sight, a field with the name above it, just far enough to stand clear of
  the page's soft end; so does the row the arrows chose (`row(index)`). Nothing
  moves under a press, a page the hand has moved since stays where it was put,
  and coming back to a window moves nothing.
- **Seeing that there is more** (`Parts/Fades.qml`): an end that goes on fades
  into the ground, so a row cut through never looks like the last one. In an
  app's window everything that scrolls has it, or says on the line it opens on
  why not (`// ends: …`).
- **Pressing and asking** (`Parts/PressArea.qml`, and `asks` on a
  `Pressable`): a press does the thing; the right button, or a finger held on
  it, asks what else it can do. A cross that appears under the pointer keeps its
  room when it is not there, and shows on the row the keys are on or a finger
  tapped too.
- **Typing** (`Parts/TypeBox.qml`, and `FindBox.qml` with a lens): a faint
  well, the accent's hairline only while it has the keys. In a form its name
  stands above it and stays there; what is inside it before you type is only an
  example. What was refused gets a red hairline until it is typed in again.
  Days and times are read as your language and your clock write them
  (`Words.day`, [languages.md](languages.md)).
- **Where what you type goes** (`Parts/Caret.qml`): one line in the accent, the
  same in every field, and a hint begins just past it (`Style.hintPast`). It
  does not blink, since a blink draws the whole screen again twice a second.
  What is selected is one tint of the accent everywhere (`Style.fillSelection`).
  A list gives the keys to its current row, so a row that holds a field is a
  `FocusScope` whose field has `focus: true`; anything else and the keys stop
  at the row.
- **A list that is read again** keeps its rows (`ScriptModel` with
  `objectProp`), so the row or the fader that has the keys still has them.
- **One of a few** (`Parts/PickBox.qml`): the same well with a chevron. A press,
  Enter, Space or Down opens them all with the chosen one checked, the arrows
  and a letter walk them, Enter takes one, Escape leaves it as it was.
- **A sentence in the middle of a page** (`Parts/Centred.qml`): its lines are
  about as long as each other, never one word alone on the last.

| Token | Value |
|---|---|
| gap | 10, niri's layout gap |
| coreHeight, coreRadius, coreOpenRadius | 52, 26, 24 (concentric with 14 px Strip windows and 14/12 px inner controls) |
| coreOpenWidth, coreOpenMin, coreOpenMax | 640, 200, 500 |
| deckWidth, todayWidth, coreSurface | 440 (Quick settings and every panel that grows from it, Everything today), 372, 640 |
| deckHead, deckButton | 34, 28 (a panel's first line, its way back and its buttons) |
| tileHeight, tileRadius, levelHeight, dayCell | 58, 14, 34, 32 |
| field, fieldRadius, rowHeight (searching / browsing), rowRadius | 56, 14, 44 / 38, 12 |
| fieldHeight, fieldCompact, fieldTall | 40, 32, 48 (a line an app types on; beside other controls; the one line a page is for) |
| appCell, appCellFull | 76, 96 (an app's tile in the empty Palette, one line of name; among every app, two) |
| iconSlot, previewSlotWidth, cardHeight, qrTile, qrRadius | 30, 50, 196, 168, 14 |
| micro / caption / body / subtitle / title / heading / display | 12 / 13 / 14 / 15 / 18 / 20 / 28 (micro names: kinds, keys, scales; caption is read: second lines and hints; display is the one large size; `setupTitle` is the same 28) |
| stepHair … stepRegionWide | 2, 4, 6, 8 (the default gap), 12, 16, 20, 28 (20 and 28 only between regions) |

## Colour

Colour is a signal. Grey (the foreground at an alpha) does the layout; the
accent says "look here" or "selected"; `Theme.waiting` (the theme's yellow)
says something waits on you or concerns you now (a row armed for a second
press, the password the Core asks for, the screen seen by others, a
recording, a low battery); `Theme.danger` (the theme's red) says something
failed or destroys work (a wrong password, an error), and nothing else is
red. Those two are for fills, lines and icons; words in them are
`Theme.waitingText` and `Theme.dangerText`, the same colours moved until they
read at 4.5:1. `Theme.qml` also reads `green`, `cyan`, `blue` and
`magenta` for the procedural Sky. Every tint is an alpha of the foreground
over the surface, and a wash stays between 4 and 10%:

| State | Alpha |
|---|---|
| hover / selected / pressed fill | 0.05 / 0.10 of the accent / 0.10 (a press also scales) |
| the Core's fill, at rest / open | 0.94 / 0.985 of the surface (open, window edges must not show through) |
| a resting control in the Core (a switch's disc off, a level, a pill) / a disc on | 0.08, 0.12 on a light theme (`fillRest`) / 0.17 of the accent |
| field fill | 0.06 |
| hairline / top highlight | 0.11 / 0.07 (in a high contrast theme the hairline is drawn to read at 3:1) |
| what cannot be used now | the faint text's, for its icon and its words alike |
| dim (and micro) / faint text | fitted per theme and phase, from 0.78 / 0.59, to read at 4.5:1 (`text_dim`, `text_faint`, [phase-themes.md](phase-themes.md)) |
| scrim | 0.30 of the background |

The same numbers serve kiln (light) and void (black), with two exceptions
that branch on the theme's mode: a hairline is stronger on a light ground
(`Parts/Bevel.qml`), and so is a resting control's fill in the Core
(`fillRest`), since a faint wash of a soft ink on paper all but vanishes. The one exception to the palette is a code a
phone camera reads: it is always near-black on white (`codeInk`,
`codePaper`), so every camera reads it in every theme. The unlit arcs of the
Wi-Fi mark are its colour at 0.22.

## Motion

Entrances take 167 ms on a decelerating curve and exits take 133 ms, about
20% quicker and also decelerating: nothing in the shell eases in. Hover,
press and selection tints take 120 ms (`recolor`), a label or glyph changing
in place 220 ms (`swap`), a section opening 260 ms (`fold`), and things
already on screen move point to point in 167 to 333 ms (the values in
`Look/Style.qml`). Raised controls and the Core's contour are one hairline
(`Parts/Bevel.qml`), the accent's only while on or chosen; inside the Core a
resting control has no line at all, only its fill (one mark per control,
[design-language.md](design-language.md)): no sheen, grain or
light that follows the pointer, since a press already scales and tints.
Launcher icons retain full colour and lift on hover when motion is enabled. The thumb in `Level.qml` magnifies nearby scale marks using
their distance from its centre. Reduced motion keeps the marks fixed and
software drawing uses a solid thumb. Neither path samples the desktop.
Software drawing also draws each stroke icon (`Parts/Icon.qml`) into a layer
of its own size, because Qt's software renderer paints a Shape past the clip
of a scrolled list; the clip holds a layer. With a GPU an icon is drawn by
Qt's curve renderer, which never draws one whose size changed between its
first two frames: another reason the text size is read before the first.
The open scrim draws an optical smoke gradient (`Scrim.qml`), and the Sky shifts with subtle Strip-coupled depth parallax as you move across
columns. An explicit Glass off setting and the high-contrast themes keep the Core solid. Otherwise glass opacity adapts automatically to light vs. dark themes (tunable
via `glass_tint = "adaptive" | "tinted" | "clear"` in `shell.toml`), and the
glass takes 10% of the phase's light at the surface's own brightness
(`Style.skyTint`, `Look/Sky.js` `tone()`, docs/design-language.md, One
material), once per palette applied. The Core returns to its resting size in 120 ms. Retints are 1.5 s.
Press scale is 0.975, given on press-down, quick and without bounce (Quick
settings' discs, app and emoji tiles, a notice's buttons), and the hit area
counter-scales so a press near an edge still lands. Nothing grows under the
pointer or under the keyboard's selection: the selection's wash says which
item is current.

One thing moves at a time. Open, a conversation at work shows it in one
place: the field's line sweeps (1.1 s a pass), while the row's rail, the
thread's line and the Core's light hold still. At rest, the most important
live mark moves (see Rest above) and the rest hold still. Today's sun holds
still in its halo.

A desktop at rest draws nothing. Anything that moves without end has the
compositor draw the whole screen again sixty times a second, for as long as
it is there, whatever its size: a slow breath on the emblem alone once kept
nearly four processor cores busy in a VM without a GPU. So nothing moves
unless something is happening, and what can go on for hours moves in steps: a
song's bars four times a second, a recording's mark with its seconds, a figure
that changes every second as plain text. `takumi debug` says what drawing the
desktop has cost since you signed in, and `test/budgets idle` measures it on a
running one ([testing.md](testing.md)).

Nothing animates on a key pressed many times an hour: the selection in the
Palette and in the app, theme and emoji grids jumps from item to item, and a
level notice's segments change at once as the volume or brightness keys are
pressed. A wrong password or a refused Enter shakes the field only when
motion is not reduced.

A few moments are allowed to be a show, each short and played once: the
Core's light running along its top edge as it opens (a line of the accent,
0.6 s) and the Sky opening
along its horizon when you choose a theme
(1.15 s). The Lock comes up at once, in the time anything
arrives (167 ms): it happens many times a day.

Rows arrive with the surface they are in, together: the Palette opens many
times a day, so its rows are not staggered (`stagger` is 0). Typing into the
Lock's line adds a dot at once, with no animation: a keystroke never animates.

`reduce_motion = true` in `shell.toml` removes movement, scaling, pulses and
loops: every movement takes no time and a press no longer scales. Changes of
opacity and colour stay (`fade`, `recolor`, `retint`, `Style.gentle()`), since
they carry meaning (a window's menu coming and going is one, `calmFade`), and a theme change still eases rather than jumping in
brightness. **Animations** in the Palette (`takumi switch motion`) sets it together
with niri's own `animations { off; }`, so windows and the Core stop moving at
once ([accessibility.md](accessibility.md)). Drawn without a GPU (a VM without 3D), nothing moves continuously and
no glow is drawn; the moments above still play, as they move only lines and
clipped pictures. Shadows are pre-rendered pictures (`Look/shadow-near.png`,
`Look/shadow-far.png`), the same with or without a GPU.

## Rules

- No pixel numbers outside `Style.qml`. No colours outside `Theme.qml`.
- Every Text is a `Label`: PlainText unless the caller escapes its own
  markup, as the result title does for its highlight.
- Every window's own file starts with `//@ pragma NativeTextRendering`, so
  words are drawn the same way in all of them.
- Icons are strokes from `Icons.js` or the app's own icon. No glyph fonts.
- Any process a surface runs has a running check so two never overlap, and a
  generation counter so a late result for an old query is dropped. A
  refresh asked for while a reading runs is not dropped: one more run
  follows it (`Poll.qml`, `Notices.qml`'s do not disturb flag).
- A number read from a file in a shell line (a battery's capacity) is checked
  to be digits before it goes into `$((...))`: an empty read there would end
  the whole line and leave every value it carries standing still.
- Lines a process still sends after it was cancelled or stopped (the ear,
  the voice) are dropped, and a closed window is never the focused one
  (`Niri.qml`).
- Parsing errors (JSON, the theme file) keep the previous value.
- `test/qml` checks that every token, theme role, icon and component the
  shell uses exists, that every screen keeps the rules in `test/ui-rules.py`,
  and runs parts of `shell/Sources/` under node
  (`test/sources.js`): the battery sum with odd reads, a refresh mid-run, do
  not disturb toggled mid-read, focus after a window closes, and stale lines
  from the ear and the voice.
