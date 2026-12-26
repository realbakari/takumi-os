# Palette

The Palette is Takumi's one command surface. `Super+Space` opens it over
whatever you are doing. You type, a ranked list appears, `Enter` acts,
`Escape` leaves. There is no app launcher, no settings app, no network menu
and no run dialog, because the Palette is all of them.

## Providers

Every row comes from a provider. A provider prints rows as JSON lines:

```json
{"id":"app:firefox","title":"Firefox","subtitle":"Web browser","icon":"firefox","keywords":"browser web","run":["gio","launch","/usr/share/applications/firefox.desktop"],"score":1}
```

The built-in ones are cases of `commands/palette/index <provider> <query>`,
plus two answered inside the shell:

| Provider | Rows | Weight |
|---|---|---|
| `apps` | installed `.desktop` entries, Flatpak apps included | 1.0 |
| windows | open windows, by title and app (from niri, in the shell) | 1.0 |
| menu | the app you are in: its `.desktop` actions and the menu it shares on the session bus, under its name (`takumi app menu rows`, read by the shell once per window; [below](#the-app-you-are-in)) | 1.0 |
| `commands` | every `takumi` command in plain words: power, toggles, update, rollback; the settings by topic and Help (below) | 0.8 |
| `keys` | the keys worth knowing: "screenshot" shows `Super+Shift+3` | 0.75 |
| `shelf` | apps you can get by name from Flathub ("Get Spotify"), web apps ("Get Outlook") and what you can remove: `takumi app shelf` | 0.7 |
| `wifi` | nearby networks and what to do with them, see [wifi.md](wifi.md) | 0.9 |
| `themes` | switch theme (shown on the shell while selected), pin a phase | 0.7 |
| `undo` | "undo", "put back", "take back" or "revert": what was changed today and can go back, newest first, whoever changed it, eight at most; the day in Earlier; **Forget what you changed** ([undo.md](undo.md#one-list-for-the-day)) | 1.0 |
| `clipboard` | what you copied, newest nearest the field, only for "clipboard", "paste", "copied" or "history" | 0.95 |
| `emoji` | emoji and symbols by name: all of them after ":" or "emoji", the three best under any other search | 0.9 |
| `calc` | arithmetic through `qalc`; Enter copies the answer | 1.1 |
| `start` | the empty Palette in the first week: what to do first ("Connect to Wi-Fi", "Pick a look"…), each row until you have used it, then Help | 1.0 |
| `again` | the empty Palette's **Pick up again**: the last things you worked in ([below](#pick-up-again)) | 1.0 |
| `bluetooth`, `sound`, `display`, `power`, `earlier`, `doctor`, `firmware`, `security` (and, for the topic itself, the Privacy & security page below), `privacy` (App permissions, below), `keyboards`, `language`, `time` (and updates: "update", "software update", "upgrade"), `hardware`, `defaults` (and, from the Doctor provider, Computer Health's parts: "battery health", "what's slow", [health.md](health.md)), `backup`, `phone`, `vpn` (and the firewall), `printer` (and scanners), `drives`, `fonts`, `login` (apps that open at login), `quit` (force quit or restart an app), `remote` (remote help), `settings` (one app's settings back), `people` (a person by name, an email to them, their number, upcoming birthdays: [people.md](people.md)), `vault` (a login's password or sign-in code, copied by its name: [vault.md](vault.md)), `notes` (a note by its title or its text, and "note buy stamps" written down as a new one: [notes.md](notes.md)), `grid` (a table by its name: [grid.md](grid.md)), `calendar` (what is on today, tomorrow or this week, and an event by its title; a row opens Calendar at its day: [calendar.md](calendar.md)), `windows` (tabs, workspace names, where an app opens, hot corners, glass, what a screen share shows, a drawing tablet), `applications` (the Apps page, below) | everyday settings, each its own `commands/palette/<name>` | 0.8 to 1.0 |
| `files` | a file by name for an everyday job: "sign lease" is "Sign lease.pdf" (Downloads, Documents, the Desktop), "trim holiday" or "cut holiday" is "Trim holiday.mp4" (Videos, its Recordings, Downloads, the Desktop), the newest five; each a conversation ([documents.md](documents.md), [capture.md](capture.md)) | 0.95 |
| `hands` | "Lend a hand" starts Hands for "hands", "lend a hand", "take over", "do it for me"; while it is on, "Stop Hands" (also for "stop") and, while it is paused, "Hands, go on". And while Hands is on, the first row for anything typed is the shell's own "Tell Hands: …", which runs `takumi hands tell` ([hands.md](hands.md)) | 1.0 |
| `recording` | "Stop recording", while the screen or you are being recorded, for "stop", "stop recording" or "end recording" ([capture.md](capture.md)) | 1.0 |
| intent | the typed sentence, for a query with a space (in the shell) | 0.3 |

Your own providers go in `~/.config/takumi/palette/<name>` (any executable).
Each is called with the query as `$1` and prints the same JSON lines.

Fields a row can carry:

| Field | Means |
|---|---|
| `id`, `title`, `subtitle` | who it is and what it says |
| `icon` (apps) or `glyph` | an app icon name, or a stroke icon from `shell/Look/Icons.js` |
| `keywords` | more words it answers to |
| `run` | the command Enter runs, as an argument list |
| `risk` | above 0, Enter asks in place first |
| `interactive` | runs in a terminal, because it asks questions |
| `preview` | 16:9 thumbnail image path (`sample.png`, themes) |
| `name` | a theme's own name, under its picture; the title says "Theme …" in the language |
| `named` | the whole name of an app to get, which finds its row first |
| `swatch` | colours to show when a theme has no `preview` image |
| `char` | a character to show instead of an icon (emoji) |
| `app` | an app's id, to show that app's own icon |
| `brief` | a few words after the title on the empty Palette, dimmer: what a message said, the workspace a window is on |
| `aside` | when, or how much, at the row's right end |
| `bars` | Wi-Fi strength, 1 to 3, drawn as the icon |
| `steady` | keeps the provider's order: no boost from how often you picked it |
| `converse` | `run` is a conversation: it runs inside the Core and talks through `lib/core.sh` |
| `card` | `run` prints a card to show in place of the rows |
| `view` | Enter opens one of the Core's own panels instead of running `run`: `messages` is Everything today |
| `search` | words Enter types into the field instead of running `run` (Settings and its topics); `run` does the same through the shell's IPC, for a shell that does not know `search` |
| `refresh` | seconds; the provider runs again that often while its rows are on show |
| `group` | the heading the row goes under instead of its kind's (the app you are in, by name) |

## Settings by topic, and Help

The shell loads `takumi palette index topics` once per Palette instance.
Settings queries use this list immediately, without waiting for the manifest.
Exact Settings queries show one directory of topics with no best-match ranking.
The Quick settings shortcut row opens the panel when selected.

Two ways in for someone who does not know the word to type:

- **Settings**, a tile on the empty Palette beside **All apps**, types
  `settings` into the field, which lists the topics: Wi-Fi, Bluetooth, Sound,
  Displays, Keyboard & mouse, Power & battery, Look, Apps, Privacy &
  security, Accessibility, Backups, and Help. Each says what is in it while
  it shows, and Enter types its own word (`wifi`, `bluetooth`, `sound`,
  `display`, `keyboard`, `power`, `theme`, `app`, `security`,
  `accessibility`, `backup`) into the field, where that topic's rows are.
  "preferences", "control panel" and "options" list them too; a search for
  one topic ("wifi") does not.
- **Help** opens the guide (`guide/`) in its own window ([below](#the-guide)). It is the last of the
  topics and, in the first week, a row on the empty Palette; "help", "guide"
  or "manual" find it at any time.

Three topics are pages of their own, so a topic never lands on a few
unrelated rows:

- **Privacy & security** (`security`, also "privacy" or "privacy &
  security", `commands/palette/security`) always lists five rows, each with
  its state: the firewall, App permissions, the fingerprint, the disk's
  encryption and Secure Boot. Where this computer has no such part it says
  so in a plain line ("This computer has no fingerprint reader", "This
  computer starts the old way (BIOS), which has no Secure Boot") instead of
  leaving the row out. Enter turns the firewall on or lists what it lets in,
  types `permissions`, adds a finger, or starts the conversation that changes
  the disk or Secure Boot.
- **App permissions** (`commands/palette/privacy`, under that heading):
  "privacy", "permissions", "camera", "location" or "screenshot" list each
  answer you gave when an app asked (`takumi privacy list`), as it stands:
  "Firefox may use the camera", "Zoom may not use the camera". Enter forgets
  it (`takumi privacy forget <app> <what>`), so the app asks again next time.
  A kind nobody has asked for says so. "microphone" says apps reach it
  without asking and opens Sound, which shows who is listening. This is where
  the portal's card sends you ([approvals.md](approvals.md)).
- **Apps** (`app`, `commands/palette/applications`): Get an app, Remove an
  app, Default apps, Open at login and All apps, each typing the word whose
  rows do it (`get`, `remove`, `default`, `login`, `apps`).
- **Accessibility** types `accessibility`, which the switches answer: the
  screen reader, zoom, high contrast, animations, pointer size and sticky
  keys, and the `Super+U` key.

`test/palette-words.js` (run by `test/palette`) types fifty words people bring
from a Mac's System Settings ("software update", "dark mode", "camera",
"login items", "night shift", "time zone", "about this mac", …) through the
Palette's own gates, providers and ranking, and checks each finds a real
first row, never Ask.

### The guide

The guide is Markdown in the tree, and `install/steps/50-user.sh` puts it at
`/usr/share/takumi/guide/` as it is. One reader, `lib/guide.py`, serves every
place it is read:

- **the Guide app** (`shell/apps/guide.qml`, `takumi guide open [page]`):
  its contents, a page, and a search over every section. A line a page marks
  with `<!-- try: words | what it says -->` is a button that opens the
  Palette with those words;
- **the Palette**: a question ("how do I…") or `help` and some words lists
  the sections that answer it (`commands/palette/guide`), and Enter opens the
  Guide there;
- **the terminal and the assistant**: `takumi guide find <words>` and
  `takumi guide read <page>`.

Every `try` is run through the real Palette by `test/guide`, and
`test/guide-rules.py` holds the pages to the rules in
[writing-the-guide.md](writing-the-guide.md).

## The app you are in

The Core shows a menu button beside the focused browser’s name. It opens
[Firefox’s menu bar](https://support.mozilla.org/en-US/kb/restore-menu-bar-firefox)
with F10 or the [Chrome or Chromium menu](https://support.google.com/chrome/answer/157179)
with Alt+F. `takumi app header` checks the focused window again before sending
the shortcut. The adjacent arrow still opens Takumi’s window actions.
Searching for `menu` also lists desktop actions when an app exports no menu.

When the Palette opens, it
knows the window you were in and shows that app's own commands, under a
heading with the app's name, as rows like any other. Typing finds them by
their words ("new private", "export", "undo"), whatever menu they live in.

- **Its actions.** The `[Desktop Action …]` groups the app's `.desktop`
  file names on its `Actions=` line
  ([the desktop entry spec](https://specifications.freedesktop.org/desktop-entry-spec/latest/extra-actions.html)):
  Firefox's New Window and New Private Window, Chromium's New Incognito
  Window, Files' New Window. Each runs its own `Exec` line (quotes kept whole,
  field codes and Flatpak's `@@` markers left out), in its own scope like any
  app the Palette opens. Their names follow the language when the file has
  one (`Name[de]`). The empty Palette shows them.
- **Its menu.** An app that shares its menu on the session bus. A GTK app built
  on GtkApplication shares its menu bar as a menu model (`org.gtk.Menus`, at
  `<its path>/menus/menubar`) and the actions behind it (`org.gtk.Actions`:
  `app.*` at its path, `win.*` at `<its path>/window/<n>`), as
  [GLib's D-Bus API](https://wiki.gnome.org/Projects/GLib/GApplication/DBusAPI)
  describes. An app that shares a `com.canonical.dbusmenu` tree (`/MenuBar/<n>`)
  is read too. Every item becomes a row: its label without the underline mark
  ("_File" is File), where it sits ("File › Recent") under it, disabled,
  hidden and separator items left out. While an app shares a menu, the
  empty Palette shows a **Menu** row; it types `menu` into the field, which
  lists every command of the app, in its menu's order.

`takumi app menu rows <app id> <pid>` finds the app (its `.desktop` file by
id, the id in lower case, or the window class its file names; on the bus, the
name it owns, which a GTK app and a Flatpak app make its app id, or a name the
window's process owns) and prints the rows. `takumi app menu do desktop|gtk|dbusmenu …`
runs one: an action's `Exec`, `org.gtk.Actions.Activate` with the item's
parameter, or a dbusmenu `Event … clicked`. The shell asks once per window
(`Providers.qml`, `readMenu`), keeps the rows, and asks again each time the
Core opens on that window, showing the kept rows meanwhile; nothing waits on
the bus while you type. Each `busctl` call gives up after two seconds.

**What shows on niri, honestly:**

| Apps | Rows |
|---|---|
| Any app whose `.desktop` file has actions: Firefox, Chromium and Chrome, Files, Text Editor, VS Code, Thunderbird, LibreOffice | its actions |
| GTK apps that give GtkApplication a menu bar (GTK 3 apps with a classic menu bar; GTK 4 apps that set one) | every item of the menu bar, and Menu |
| GNOME's libadwaita apps (Text Editor, Files, Calculator, …) | their actions only: they keep their commands in a menu inside the window (its "primary menu"), which is not shared on the bus, and they set no menu bar |
| Qt and KDE apps | their actions only: Qt shares a menu bar on the bus only when something there collects menus for a global menu bar (`com.canonical.AppMenu.Registrar`) or the compositor speaks KDE's appmenu protocol, and niri does neither. Takumi does not claim that name: a Qt app would then take the menu bar out of its window, and niri cannot say which window a menu belongs to |
| Electron and Chromium-based apps (VS Code, Discord, Slack) | their actions only: they share a menu over dbusmenu on X11 only |
| Firefox, Thunderbird | their actions only: their menus are drawn by themselves |
| Takumi's own apps, the terminal | none |

A GTK app's window actions (`win.*`) are offered only while the app has one
window: niri does not speak GTK's protocol that names a window's object path
(`gtk_shell1`), so with two windows Takumi cannot know which one an action
would reach, and offers the app's own actions alone.

`test/appmenu` checks the rows and the calls against fake `.desktop` files
and a fake `busctl` answering as GLib and libdbusmenu do. Which apps on a
real Takumi share what is to be confirmed app by app on a running session:
`takumi app menu rows <app id> <pid>` (`niri msg --json focused-window` gives
both) prints exactly what the Palette will show.

## Clipboard history and emoji

![Emoji by name](screens/emoji.jpg)

`takumi-clipboard.service` keeps what you copy, text and pictures, the last
200, in `cliphist`. A password manager marks its copies sensitive and those are
never written down (`commands/clipboard/keep`); it notes when each copy was
kept, for Earlier ([earlier.md](earlier.md)). One copy larger than 32 MB
(a long video, a huge picture) is not kept either, so the history stays quick
to open; it still pastes as usual, and the first time in a login the Core
says "A large copy was not kept in the clipboard history (over 32 MB)". The
history shows only when
you ask for it, `Super+P` or typing "clipboard", "paste", "copied" or
"history" (more words narrow it), so a copy never turns up under another
search. Enter puts the copy back and pastes it into the app you were in, with
the paste key `Super+V` sends, which works in the terminal too. An expired
entry leaves the current copy untouched. If automatic paste or emoji
typing fails, the Core offers manual paste. "Clear the clipboard history"
asks first and removes the copy times from Earlier after the history clears.

On Wayland a copy lives in the app it came from: close the app and there is
nothing to paste. When its executable is installed, `takumi-clipboard-hold.service` runs
[wl-clip-persist](https://github.com/Linus789/wl-clip-persist), which keeps
its own copy of each clipboard selection (`--clipboard regular`, never the
middle-click one) and offers it once the app is gone, so a copy outlives its
window. A password manager's copy carries the `x-kde-passwordManagerHint`
type and is never kept (`--all-mime-type-regex '^(?!x-kde-passwordManagerHint).+'`):
it pastes only while the manager is open, and its clearing the clipboard
still clears it. A copy over 32 MB is not kept either, as for the history.

`Super+.`, `Super+;` and `Super+Ctrl+Space` open the Core on ":", which opens
the visual Emoji Grid (`EmojiGrid.qml`) over 1,774 emoji and symbols by name
(the popular ones first and answering to everyday words: "lol", "thanks",
"party"). Arrow keys move in 2D and Enter types the emoji where you were and
copies it. Any other search of three letters or more shows the three best at
the bottom: "fire" finds 🔥 under Firefox.

Typing `theme`, `themes` or `look` (or clicking **Look** in Quick settings)
opens the **theme gallery** (`ThemeGrid.qml`), and so do the words a Mac or
Windows gives it: "appearance", "wallpaper", "desktop picture", and "dark
mode" or "light mode", which open it on that filter. Each picture shows a
small window in the theme's colours over its sky. The gallery starts on the
theme in use when it matches the filter, scrolled into view. Without a GPU
the pictures have square corners, because the shader that rounds them draws
nothing in software. An empty gallery says why: no theme matches the words,
none is dark or light, or no theme folder could be read. A home with no
look yet still lists every theme. It fits up to three columns,
wrapping the controls into two rows on narrow screens. The All, Dark and
Light filters show their counts. Use `Tab` and `Shift+Tab` to step through
them or type "dark theme" or "theme light". The phase control offers Auto,
Dawn, Day, Dusk and Night. The chosen phase is the one in
`~/.config/takumi/phase.toml` (`Theme.phasePin`): Auto while the sky follows
the clock, or the pinned phase. A small mark sits under the phase the sky
shows now (`Theme.phaseInUse`), so Auto never repeats its name. Resting the
pointer on a phase for 210 ms shows it on the shell and Sky and leaving it puts the
phase in use back (`Theme.endPhasePreview`). Page Up and Page Down move a
screenful of cards. Only the gallery drives previews while it is visible.
The Sky holds the last complete frame while the next picture loads, and
late replies from older selections are discarded. Returning to the same theme
and phase during one opening reuses its fitted colours. Browsing keeps app
icons cached until Takumi applies a theme. The filters are grey: the
tab's one accent is a ring round the picture you are on. Each name appears
under its picture, with four colour swatches where space allows. The current
theme shows "In use" instead of swatches. A name does not change weight when
selected, so it never changes width, and nothing rises in when the gallery
opens, because it opens many times a day. The arrow keys and the pointer
move one selection, so the theme on show is always the one Enter applies; a
card the arrows scroll under a resting pointer does not take the selection
back. Both grids compare pointer positions in the scene (`Parts/TileGrid.qml`),
so moving the mouse works immediately after an arrow key.

Pressing `Super+K` (or `Super+Shift+/`) opens the native themed **Keys**
sheet (`KeysSheet.qml`) inside the Core; typing any letter jumps straight into
Palette search.

## Matching and ranking

Every word of the query must appear somewhere in a row's title, subtitle or
keywords, ignoring case, accents and hyphens: "wifi off" finds "Turn Wi-Fi off",
"turn off wifi" too; or the title is a near miss of it (below). Both rules
are `matches()` in `shell/Look/Rank.js`, checked by `test/logic`.

**A word is looked for where words begin**: after a space or a mark, and at a
capital inside a word, so "office" finds LibreOffice. In scripts that put no
space between words, each letter begins one. From five letters a word also
counts inside another ("bildschirm" in Sperrbildschirm), and one or two
letters count only at the start of a word of the name. What is only a scrap of
some other word ("ter" in Printer) answers when nothing better does, and goes
as soon as one row holds the query properly. Once a row's name answers, at
most three rows that merely mention the word in the line under theirs stay:
"files" is Files, not every app that opens some. The letters that light up in
a title are the ones that were found.

A row that
makes a big change (risk 2: Erase this computer, Update Takumi, Secure Boot)
answers to its title and keywords only, never its subtitle, so "wifi" does
not find Erase this computer for its "saved Wi-Fi" (`bigChangeFits` in
`Providers.qml`).

A row's score is the provider's score times its weight, plus a boost: the
query is the whole title or the whole name of an app to get (0.9), is a whole word of the title (0.55), starts the title or a word of it (0.5),
is one of its keywords (0.35) or part of one (0.15 to 0.3, by how much of the keyword it is: "power" is
half of "powerpoint"), every word of a longer query is in the title (0.4),
or the title holds the query (0.3). A title that is a near miss of a
one-word query takes 0.2, so it shows under every true match: the initials of
its words ("vsc" is Visual Studio Code, from three letters, or two for a
two-word title), or one slip after the first letter of a word of five letters
or more, or of the start of one: a letter missing, extra, wrong or two
swapped ("firfox", "thunderbrid"). Near misses are read from titles only and
apply to the catalogues the shell holds (apps, commands, keys, themes). A query that names a row's kind
("power", "bluetooth", "wifi") adds 0.35 to that kind's rows, and small words ("the", "my") count for nothing, so the word
for a subject finds the subject before an app that mentions it. Each time you pick a row it gains 0.05, from
`~/.local/state/takumi/palette/history`, unless it is steady. The assistant's row
never takes a boost: its title is the query itself. It is first when what is typed reads as a sentence and last
otherwise, so a sentence never comes back with "no results".

## Your apps, without typing

The empty Palette has a row of six tiles between the rows and the field: the
four apps you open most (the everyday ones, Firefox, Files, Terminal, Text
Editor, Writer and Celluloid, until your own use takes over), then
**Settings** and **All apps**.
`Down` from the nearest row reaches it and `Left` / `Right` move along it.
The page has one current item, a row or a tile: the current tile wears the
current row's light, as tall as what is in it (the icon, its name and the same
air above and under them), with no rail. In the row a tile's name is one line,
so every name sits on the same baseline; the grid of every app gives it two. A
name too long first drops a leading maker's word the rest still names (Google
Chrome is **Chrome** there, GNOME Text Editor **Text Editor**), and only then
is it cut short. The full
name is still what search matches and what a screen reader says. Moving the pointer onto a tile
makes it the current one, so there is never a second box beside it; a
pointer that was already resting where a tile appears takes nothing from
the keys. The grid of every app behaves the same way.

Typing `apps` (or `all apps`, `applications`) shows every app as a grid of
icons, A to Z. The arrow keys move through it, `Enter` or a click opens one,
and typing on finds an app by name instead, or offers to get one. Both read the
same list as the App provider (`takumi palette index apps`), so they leave out
helper entries the same way, and an app you open from them counts towards the
row like one opened from a search. That list honours override files the way
every desktop does: one in `~/.local/share/applications` replaces the system
entry of the same name, and `Hidden=true` there removes it. An app that has the
name of one of Takumi's own goes by its other one: with Takumi's Files here,
GNOME's Files is **Nautilus**.

## Pick up again

Above the tiles, the empty Palette offers what you were in the middle of
(`commands/palette/again`): up to three windows you spent five minutes or more
in since yesterday morning, the latest first, each with its app's icon and when
you last had it in front ("14:02", or "Yesterday 14:02"). Enter goes to the window when it is still open on another workspace,
and opens its document again when it is closed. A closed window whose document
cannot be found again (`~/.local/share/recently-used.xbel` says where files
are) is not offered, and neither is what is already on the workspace in front
of you. It reads app history ([earlier.md](earlier.md#app-history)): with that
off there is nothing to offer, and while the screen is shared nothing is asked.

Under it, the last three different messages of today: who, what it said, and
when. Enter opens Everything today; searched for by name, the same row copies
what the message said.

## Reading the results

What you type is the largest text in the Palette: 20 px in a 56 px field,
above rows at 15. The field has the keys the whole time the Palette is open,
so it is lit lightly: one even fill, a hairline of the accent, and the caret.
The caret stands where typed text starts and the placeholder begins just past
it, so neither covers the other; it is the one every field in Takumi has
([shell.md](shell.md#what-every-page-is-worked-with)), and it does not blink.
A step that failed
turns the hairline and a faint wash red. The selected row
is one even wash, 10% of the accent, with a narrow rail at its left edge; the
rail is the mark. It moves immediately when you press an arrow key.

A heading says how many rows its group holds only when the list holds more
than it shows and the group has more than four; otherwise the number would only
repeat what you see. A row fades as it passes the list's edge, so the list
never ends on half a line of words. All apps always gives its count. A chevron marks a row that opens
another view or fills in a more specific search. The mark at the right
edge of a long list shows how much you can see and where you are in it.
Pressing the **Esc** button in the field does the same as the key. At rest it is
its word alone, at the dim text level (4.5:1); under the pointer it takes a
key's outline, 3:1 on the field (`key_edge`, fitted per theme).
For a password that button becomes **Show** or **Hide**, and keeps its outline.

## Keys inside the Palette

| Keys | Does |
|---|---|
| `Enter` | Run the selected row (a row that asks: the first Enter arms it, the second runs it) |
| `Shift+Enter` | Run an armed row that makes a big change (risk 2); Enter alone does not |
| `Ctrl+Enter` | Run and keep the Palette open |
| `Up` / `Down` | Move away from / towards the field; results stack upward. From the nearest row, `Down` reaches the app row. With the capsule at the top the rows run downward from the field, so `Down` moves away from it and `Up` towards it and to the app row ([shell.md](shell.md#capsule-at-the-top)) |
| `Left` / `Right` | Move along the app row, or through the grid of every app |
| `PageUp` / `PageDown` | One visible page in All apps, six rows in lists |
| `Ctrl+Up` / `Ctrl+Down` | Cross the nearest group heading in that direction and select the first result beyond it |
| `Alt+1..9` | Run the nth row (`Super+1..9` stays with niri's workspaces) |
| `Ctrl+U` | Clear |
| `Escape` | Clear, then close |

Two moments borrow the Palette:

- **A conversation**, such as joining a Wi-Fi network. Only the row it is
  about stays, and a second field asks what the command needs; what you type
  there never reaches a provider. `Enter` answers, `Escape` clears, then
  stops. See "Conversations" in [shell.md](shell.md) and `lib/core.sh`.
- **A card**, such as sharing a network. It takes the rows' place. `Enter`
  shows or hides its secret, `Escape` goes back, typing searches again.

## Why one surface

Most desktops have a launcher, a menu, a bar with panels, and a settings
hierarchy. Takumi collapses them because a person leaving macOS already
knows one gesture, `Cmd+Space`, and reaches for it for everything. Making
that gesture answer everything is the single biggest "this is better"
moment in the first ten minutes.

## Implementation

The Palette is the Core's open state (`shell/Core/Open.qml`): it grows out of
the capsule rather than appearing as a window. `shell/Core/Providers.qml`
caches static catalogues (`apps`, `commands`, `keys`, `themes`) in memory per
session for synchronous filtering. Populated indexes recheck after 160 ms if the Palette stays open.
During a burst of openings within five seconds, the other catalogues are
reused if available. Apps prepare their tiles when idle. Apps and themes keep their unfiltered grids so icons and sample pictures can stay loaded. One query parser
chooses the grid and its filter together, so entering Emoji cannot briefly
apply its colon to the theme list. The empty Palette can reuse its last
complete set of results for 15 seconds, checking again after 160 ms on a
return visit. After half that lifetime a short visit can refresh the cache
in the background without changing the next page. Starting or stopping screen sharing clears those results and
invalidates pending responses immediately. During a share, the Palette
omits notice and clipboard history and uses app names for window results.
Grids leave the focused app's menu unread until a list needs it. An emoji grid
uses its unfiltered page prepared during startup idle time. Leaving the
Palette invalidates pending query results. Elsewhere
the Palette gates dynamic topic providers by
query relevance, and merges rows as they arrive. Rows the shell holds already answer at every letter; only those that
start a process wait 40 ms for the next one, under a generation counter. Sizes, colours and motion are in [shell.md](shell.md).

## Moving through All apps

The grid uses 96-pixel rows (`Style.appCellFull`) with 44-pixel icon boxes at
the default text size; the empty Palette's row is 76 (`Style.appCell`), an
icon and one line. Two rows on either side of the view can stay loaded while the
grid scrolls. The grid and search share one app index read. Returning tiles
appear at full opacity. An unchanged app
index leaves the grid alone, and a changed index keeps the selected app
by ID when it is still present.
