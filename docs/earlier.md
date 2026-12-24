# Earlier

Earlier is your day as a timeline, to get things back. It reads what Takumi
already keeps, puts it on one scale from midnight to midnight, and offers what
can be done with each moment: a file as the two o'clock backup kept it, the
link you copied this morning, the message you swiped away, the app you had
open before lunch. It is an app of its own, `shell/apps/earlier.qml`, with the
Core's look; the work is done by `takumi earlier` commands
(`lib/earlier.sh`), and the window only shows the day and asks them to act.

Files reads `takumi earlier versions <path>` when you ask for earlier versions.
It returns JSON lines with the snapshot ID and Unix time, newest first,
from the local change index. This lists recorded changes, not every backup.
An entry for a removed file uses the last snapshot before removal.

The Sky and workspace map share `Parts/DayRail.qml`. Selecting an elapsed
minute runs `takumi earlier open "today HH:MM"`. Outside screen sharing the map asks for
`takumi earlier rhythm` when opened. Sharing hides the counts and window titles. This reads existing local app samples
and returns 48 half-hour counts in local time, or an empty array with app
history off or missing. It creates no new history. The map does not request
the clipboard, file listing or message text.

For native app moments, Earlier matches the shared `org.quickshell` window
title to a Takumi desktop entry. Opening that entry focuses the matching
window if present.

## Opening it

- **Earlier** in the Palette's apps, or `takumi earlier open`.
- A moment typed in the Palette: "yesterday 3pm", "monday morning",
  "earlier 11:00", "3 days ago". The row says where it goes ("Go back to
  yesterday, 15:00") and the window opens there, the nearest moment chosen.
  A day alone ("yesterday") goes back through it, to its last moment.
- "restore" offers **Get back a file from earlier**, which opens it on files
  alone.
- An open window is asked to go there instead
  (`qs -p …/earlier.qml ipc call earlier go <epoch> <filter>`).

Words for a time are `earlier_when` in `lib/earlier.sh`: a day (today,
yesterday, a weekday, "last friday", "N days ago", `YYYY-MM-DD`), a time
("3pm", "3:30 pm", "15:00", noon, morning 09:00, afternoon 14:00, evening
19:00, night 22:00), or both. A time still to come today means yesterday's.
A bare number is not a time ("3" could be anything). The Palette offers the
row only when the words start with a day or a time, so "monitor" or "sun"
stay quiet.

## The window

When space is tight, day navigation sits below the date and search. Filters
and source controls wrap, and hour labels thin out while the ticks stay in
place. The empty day's explanation scrolls in the space between the timeline
and source controls. Clearing an empty search also clears the field.

From the top:

- **The day** is named in the window's bar ("Today", "Monday"), with its date
  beside it in your language's order. Under the bar,
  **Go to yesterday** and, on an earlier day, **Go to Tuesday** or **Back to
  today**, and the search. The
  search narrows the day to the moments whose words hold every word typed.
- **What to show**: Everything, Files, Copied, Messages, Apps, each with how
  many. The one on show is the foreground's wash; the accent is kept for the
  moment and the line.
- **The scale**: the day from midnight to midnight, a quiet tick each hour
  and a longer one with its time every three, grey bars for how much happened
  in each quarter of an hour, a fainter band under them where the computer
  was in use (app history), and the line in the accent where you are, with
  its time over it. Today's hours still to come are fainter. Press or drag on
  it and the line follows the pointer while the nearest moment is chosen;
  letting go settles the line on that moment. The wheel steps moment by
  moment.
- **The moments**, hour by hour, each under its hour when it is the first of
  it: its time, an icon (the app's own for a message or an app, a stroke icon
  for the rest), what it is and where it came from. The chosen one has the
  Palette's wash and accent rail and its buttons; under the pointer any row
  shows its buttons. What a button did stays under the row in words: grey
  when it is done, amber when it waits on you ("Plug in T7 to get this
  version back"), red only when it failed.
- **The footer**: where the backups stand ("Backed up 12 min ago to T7",
  "Reading the backups on T7…"), a dot, app history with **Turn off** or
  **Turn on**, and the keys where there is room. Too narrow for one line, the
  two statements take a line each, without the dot, app history kept with its
  button, so the footer is never more than two lines. The footer and the band
  above the moments stand on the page's own ground, so a row scrolled under
  them is covered. The window goes no smaller than 480 by 480, where the kinds
  keep to one line and two moments show under both day buttons.

| Key | Does |
|---|---|
| `↑` `↓` | the moment before or after |
| `←` `→` | the hour before or after that holds something, at its first moment |
| `Page Up` `Page Down`, `[` `]` | the day before or after, at the same time of day |
| `Home` `End` | the first and the last moment |
| `Tab` `Shift+Tab` | choose one of the moment's buttons; past the last, the page's own (what to show, the days, Turn off app history), then back to the moments |
| `Enter` | press it (the first, unless another is chosen) |
| `Alt+1` … `Alt+6` | Everything, Changes, Files, Copied, Messages, Apps |
| typing, `/`, `Ctrl+F` | search the day |
| `Esc` | clear the search, then show everything, then close |

Nothing moves as you go through the day: the line jumps, the list jumps to the
moment, the rail jumps (you do it many times a minute). A press gives like
every press in the shell, and with reduced motion that stops too.

A day with nothing in it says why and what Earlier will show once it has
history: each source, where it stands, and the one thing that turns it on
(**Set up backups** opens the Core on backups, **Turn on app history**). A
search or a kind that leaves nothing says so and offers **Clear the search**
or **Show everything**. Nothing is said before the day has been read, so the
window never flashes empty.

## What it reads

| Moment | From | Buttons |
|---|---|---|
| A version (a file the backups kept) | the hourly backups: what each backup changed since the one before (`restic diff`), read once per backup | **Restore this version**, **Open**; a deleted file: **Restore it** |
| A file changed since the last backup | the file's own time, under your home folder | **Open**, **Show in Files** |
| A copy | the clipboard history (cliphist) and when each copy was kept | **Copy again** |
| A message | `notices.jsonl`, what apps said | **Copy again**, **Open Mail** (the app, when this computer has it) |
| An app | app history: the app and window in front, once a minute, one moment while the same window stays in front, with how long | **Open Firefox** |
| An update or a restore point | the rooms' state, `/var/lib/takumi/state` (names only) | **Show the systems** (the Palette's rooms) |
| What you changed | your own record, `~/.local/state/takumi/changes.jsonl` ([undo.md](undo.md#one-list-for-the-day)): one moment a thing, "Do not disturb · on", with who (you, or a routine), whether it goes back, what stays or why it cannot | **Undo** (`takumi undo --json <change>`), then **Do it again** |
| What Ask changed | the assistant's transcript: one moment a conversation that changed something, "Ask changed 2 things", with what ran, what cannot be taken back or only by you, what stays, and what you asked | **Undo** (`takumi intent undo --json <id>`, [intent.md](intent.md)), while any of it can be put back; then the row says "Put back" |
| What Hands did | Hands' record of each session, `~/.local/state/takumi/hands/` ([hands.md](hands.md)): one moment an act on the computer, "Hands pressed Send in Mail", "Hands ran takumi theme set ember", with where it acted, what cannot be taken back and what stays | **Undo** for a Takumi command that declares what puts it back: runs that line |
| What an agent changed | the agents' ledger, `~/.local/state/takumi/agents/ledger.tsv` ([development.md](development.md)): one moment a Takumi command that changed something, "Claude Code ran takumi switch glass on", with what stays, what is yours to do or what cannot be taken back | **Undo** (`takumi agent undo <time>`) while it can be put back; then the row says "Put back" |

**Versions.** `takumi earlier index` lists the backups (`restic snapshots
--json`) and, for each backup not read yet, what changed since the one before
it (`restic diff --json`), into `~/.local/state/takumi/earlier/backups.tsv`.
Files only, none hidden or inside a hidden folder, at most 300 per backup (one
row counts the rest and opens the backups). The first backup lists nothing,
since all of it is new. It runs after every backup, while the disk is still
open (`takumi backup now`), and as the window opens; when the disk is not
plugged in, what was read before still shows. A backup restic lets go (every
hour for a day, every day for a month) takes its rows with it, because its
versions can no longer be restored; older days show what the daily backups
kept.

**Restoring** (`takumi earlier restore <backup> <path>`) writes the version
beside the file, named for when the backup was made: `Report (14.00).odt`,
`Report (6 Dec 14.00).odt` on another day, `Report (14.00) 2.odt` when that
name is taken. A deleted file comes back into its folder, made again when it
went too. It never replaces anything: the version is written to a hidden file
in the same folder and moved to a name nothing has. Only files in your home
folder, which is what the backups hold. The key comes from the keyring as for
every backup; when the keyring lost it, the words say to open **Restore files
from a backup** once to type it.

**Files changed since the last backup** are found by their time (`find` under
your home folder, six folders deep, on its own disk), leaving out hidden files
and folders, `node_modules`, `__pycache__` and `~/Backups`. A file shows once,
at its last change. With backups off every changed file of the day shows this
way.

**Copies** are timed by `takumi clipboard keep`, which notes
`<epoch>\t<cliphist id>` in `~/.local/state/takumi/clipboard-times.tsv` as it
keeps each copy (the newest 500). A password manager's copy is neither kept
nor timed. A copy the history has let go is not shown. **Copy again** puts it
back on the clipboard and pastes nothing.

**Apps** are found by their window's app id, their entry's id or window class,
or their name, among the `.desktop` entries (yours first, then Flatpak's, then
the system's). **Open** goes to a window of that app when one is open (niri),
else opens it.

## The Horizon

On a workspace with nothing open the Sky draws today along the line of its
picture (`shell/Sky/Horizon.qml`, placed by `shell/Look/Horizon.js`):

- **Behind now** stand the apps you worked in, as wide as the time they took
  and as tall as how long it was, with their minutes.
- **Ahead** the day's events, reminders and timers are outlined in dashes.
  When not every name fits, the soonest keep theirs and the rest show when you
  point at them.
- **Below** hangs what an agent or Ask changed for you, each with **Undo**
  (the same way back as `takumi agent undo`, asked for by the time it ran), or
  the words that it cannot be taken back or that Undo cannot do it. **Undo in
  part** is for one that leaves something behind ([undo.md](undo.md)).
- **A sentence** at the top left says it: "5 hours in, 3 things ahead."

Press the summary, the clock or the line ahead to open Today. Press an app
icon to visit the middle of its stretch, even if the icon is wider than the
stretch. Press or drag along the elapsed line to go back. The words then say the moment
and a small drawing shows how the windows stood. **Open it like this** runs
`takumi earlier reopen <epoch>`; **Show this moment in Earlier** opens this
app there. Pressing elsewhere returns to now.

**Reopening.** `takumi earlier reopen "10:34"` does the same from anywhere, for
any day app history still holds. Windows still open are brought to this
workspace, closed ones open again, then the order, the stacks and the widths
are put back. Nothing is closed. A document comes back when its app wrote it
into `~/.local/share/recently-used.xbel`. A page, a tab or a scroll position is
the app's own to remember: a browser opens where it opens. A private window was
never noted, so it does not come back. The last line says how many did.

**What it reads.** `takumi earlier horizon` prints the day as one object. It
holds app names and minutes, never a window's title, a file or what you copied,
because anyone passing sees the desktop. The titles of today's events and
reminders are on it. Window titles are read only when you go back
(`takumi earlier desks`) and dropped when you leave. While the screen is shared
no name is drawn at all. With app history off, the line shows what is ahead and
what was changed, and there is nothing to go back to.

**How the windows stood** is noted by the same recorder as app history, when it
changed, in `~/.local/state/takumi/desks.jsonl`: `{t, w: [{app, title, col,
row, wide, tall, float, front}]}`, the workspace in front, widths as shares of
the screen. It follows app history in everything: only you can read it, 14
days, never backed up, off with it and forgotten with it. The recorder also
counts today's minutes for each workspace, in `work-today.json`, for
[your work](the-strip.md#your-work); a new day starts it afresh.

**Reading it over a picture.** Each theme says where its picture's line lies
(`[meta] horizon`, [phase-themes.md](phase-themes.md)). The picture is sampled
once, small, and only as much of the theme's background as the words need for
4.5:1 is laid over it, in one band that fades out above and below (`haze` in
`Horizon.js`; the brightest tenth of the samples does not decide, and each word
has a faint edge in the background's colour for what is left). A dark, calm
picture gets none. An hour that still could not be read is not drawn. A picture
with a bright line of its own at that height (Ion's; `ridged`) has it covered
with the picture just above and below, so the day's line is the only one. Over
the painted sky, names keep clear of its sun and moon (`disc()` in `Sky.js`).

It needs room: 900 points across, 230 above the line and 210 below, which a
1366 by 768 laptop has. A smaller screen keeps the clock (`Daylight.qml`), and so does
`takumi switch horizon off` ("Your day on the desktop" in the Palette), which
writes `sky_day = "clock"` in `~/.config/takumi/shell.toml`. The Sky takes the
pointer and never the keyboard; with keys, Earlier and `takumi earlier reopen`
do the same.

## App history

Nothing else on the computer records which app you use, so Earlier has a small
recorder of its own, `takumi-activity.service` (`takumi earlier record`). Once
a minute it notes the app in front and its window's title:

```
~/.local/state/takumi/activity.tsv     <epoch>\t<app id>\t<title>, only you can read it (0600)
```

- Nothing while the screen is locked, and nothing with no window in front.
- A private browser window (Private Browsing, Incognito, InPrivate) is noted
  by its app alone, never its title.
- Nothing older than 14 days: it is let go every hour.
- It stays on this computer. Backups leave it out (`backup_excludes` in
  `lib/backup.sh`), and only Earlier and its Horizon read the file
  (`test/earlier-app` checks). The assistant is given none of it, with one exception you press
  for yourself: **Summarise my session** in Focus sends the apps and window
  titles of that one session, and says so on the button's line
  ([focus.md](focus.md#the-assistants-summary)).
  Window titles can say private things, such as a document's or a person's
  name.

It is on until you turn it off, and the window says so in its footer.
**Turn off** (`takumi earlier apps off`, or "app history" in the Palette)
writes `~/.config/takumi/app-history-off` and stops the service, which then
does not start at login (`ConditionPathExists=!`); what it noted stays until
**Forget app history** (`takumi earlier apps forget`), which asks first.

## Commands

```
takumi earlier open [<when>] [--files]        the window, at a moment, on files alone
takumi earlier versions <path>                hidden: list indexed versions, newest first; 3 when backups are off
takumi earlier backups                        hidden: open the Palette on backups, for Files' "Set up backups"
takumi earlier restore [--json] <backup> <path>   a version beside the file, never over it
takumi earlier apps <on|off|forget|status>    app history
takumi earlier reopen <when>                  your windows as they stood then
takumi earlier day [<day>]                    hidden: one day as JSON, for the window
takumi earlier index [--quiet]                hidden: read what new backups changed
takumi earlier copy <id> | --text <text>      hidden: put a copy or a message back on the clipboard
takumi earlier app <app>                      hidden: go to an app's window, or open it
takumi earlier file [--show] <path>           hidden: open a file, or show it in Files
takumi earlier record [--once]                hidden: the recorder, once a minute
takumi earlier horizon                        hidden: today as the Sky draws it, as JSON, without titles
takumi earlier desks                          hidden: how the windows stood through today, as JSON
```

`restore` exits 0 saved · 1 failed · 2 not set up, or not a file in your home
folder · 3 the backup disk is not plugged in (the window says it in amber).
`index` exits 0 read or nothing to read · 1 failed · 3 the disk is away.
`reopen` exits 0 all back · 4 some are not · 1 none · 2 usage.

`takumi earlier day` prints one object: `day`, `title`, `subtitle`, `prev`,
`next`, `prevName`, `nextName`, `start`, `end`, `now`, `today`, `sources`
(`backups`: `on`, `off` or `away`, `backupWords`, `place`, `clipboard`,
`apps`), and `moments` in order of time, each
`{t, end, kind, title, detail, icon, glyph, find, actions: [{label, run}]}`.
Every `run` is a `takumi` command or the Core's IPC; the window runs it as
given and reads its last line (or `{saved, name, words}` from `restore
--json`).

## Files

```
shell/apps/earlier.qml                 the window: one Quickshell process (qs -p), started in the unit takumi-earlier
shell/apps/Earlier/                    EarlierModel (the day, the choice, the actions), EarlierPage, DayScale,
                                       MomentRow, ActionButton, EmptyDay
lib/earlier.sh                         the sources, words for a time, the index, a day as JSON
lib/horizon.sh                         the Horizon: today as a line, how the windows stood
shell/Sky/Horizon.qml, shell/Look/Horizon.js   the Horizon drawn, and where everything on it goes
commands/earlier/                      the commands above
default/applications/takumi-earlier.desktop, default/app-faces/takumi-earlier.svg   the app and its icon
default/systemd/user/takumi-activity.service   app history, started by takumi-session
~/.local/state/takumi/earlier/         snapshots.tsv, backups.tsv, indexed: the backups as read
~/.local/state/takumi/activity.tsv     app history
~/.local/state/takumi/desks.jsonl      how the windows stood, when it changed
~/.local/state/takumi/work-today.json  today's minutes by workspace
~/.local/state/takumi/clipboard-times.tsv   when each copy was kept
~/.config/takumi/app-history-off       app history is off
```

## Not done

- **Versions between backups.** A file changed three times in an hour has the
  version the next backup kept, not each one.
- **A whole folder** back at once: restore copies files one at a time; for a
  folder, **Open the backups** shows every backup in Files.
- **Rooms' files.** An update or a restore point is a moment, but files of the
  system are not offered: going back to a system is `takumi rollback`.
- **Searching across days.** The search is the day's.
- **What was inside a window** when it is reopened: the app decides, beyond a
  document it noted as used.
- **Browser history** is the browser's own; Earlier shows the window's title.

## Testing

`test/horizon` runs the Horizon's commands against a fake niri; `test/logic`
checks where its blocks, labels and haze go.

`test/earlier-app` runs on any machine with fake restic, cliphist, niri,
wl-copy, qs and systemd: the backups read once (offsets in restic's times,
hidden files and the first backup left out, a backup let go taking its rows),
a day from every source in order of time, words for a time, a version restored
beside the file and never over it (and refused outside your home folder), a
copy put back, an app found by its window or its entry, app history (a private
window's title, the lock, 14 days, off and forget), the window's ways in, and
the Palette's rows. `test/qml` checks the window's tokens, icons and imports.
What a fake cannot show (the window drawn, restic against a real disk, niri's
focus) is checked in the VM.
