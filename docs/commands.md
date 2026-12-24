# Commands

Everything Takumi can do is a command, and every command is one file:

```
commands/<group>/<name>      takumi <group> <name>
commands/<group>/main        takumi <group>       (the group itself, as in `takumi update`)
commands/groups.tsv          one line per group: its name, a tab, what it is for
```

`takumi` (and its short name `tk`) is `bin/takumi`, the only thing in `bin/`.
It runs `takumi wifi join "Corner Café"` as `commands/wifi/join "Corner Café"`.
The Palette, Quick settings, Intent, the niri binds, the systemd units and the
commands themselves all call `takumi <group> <name>`, so there is one way in.

## ABOUT

A command says what it is in the lines right under its first line, between
`: <<'ABOUT'` and `ABOUT`. Bash reads that block as a note to itself and
skips it, and the router reads it as the command's card:

```bash
#!/usr/bin/env bash
: <<'ABOUT'
summary: Switch to a theme by name and re-render the current phase
usage: <name>
example: takumi theme set ember
risk: 0
ABOUT
set -euo pipefail
```

One `key: value` per line; the value is the rest of the line, quotes and all
(`example: takumi wifi join "Corner Café"`). The group and the name are the
file's place in `commands/`, so they are never written down twice.

| Key | Required | Meaning |
|---|---|---|
| `summary` | yes | one line, shown in help, the Palette and the Intent manifest |
| `risk` | yes | `0`, `1` or `2`; see [intent.md](intent.md) |
| `usage` | no | the arguments, shown in help and used by Intent to check what it fills in |
| `example` | no, repeatable | shown in help, and given to the model as an example |
| `sudo` | no | `yes` when the command asks for root; help says so |
| `hidden` | no | `yes` keeps it out of help, the Palette and the manifest |
| `alias` | no, repeatable | another `group name` that runs this command |
| `title` | no | the Palette row's label in plain words: `title: Shut down` |
| `words` | no | more words the Palette finds it by: `words: shutdown turn off` |
| `glyph` | no | the row's stroke icon, a name from `shell/Look/Icons.js` |
| `interactive` | no | `yes` when it asks questions or needs a password, so the Palette runs it in a terminal |
| `converse` | no | `yes` when it talks through `lib/core.sh`, so the Palette runs it as a conversation in the Core |
| `undo` | for risk 1 and 2, repeatable | how it goes back: the line that puts it back (`firewall deny {1}`), `said` (as it runs), `part … · what stays`, `hand · what you do`, `never · what is gone`, or `nothing`; a line can be for some arguments only (`off: never · …`). A promise to go back needs its proof ([undo.md](undo.md)) |
| `says` | no | `first`: a `said` command that says its way back before it changes anything, so it can be asked what would put a thing back without doing it ([undo.md](undo.md#only-while-it-still-stands)) |
| `thing` | no | what a change of it is called in the list of the day's changes: `thing: Text size`; the title when left out |
| `record` | no | `no` keeps its runs out of that list: the commands that put things back |
| `touches` | no | what a kata may be kept away from: `display`, `power`, `wifi`, `bluetooth`, `sound`, `focus`, `theme`, `apps`, `files`, or `itself` when it changes only what a kata's own app remembers. A command with it can be a step in Kata, so it must say how it goes back and answer without asking ([kata.md](kata.md)) |
| `secret` | no | `yes` when it prints a password, a key or a code meant for you alone (`vault key`, `wifi share`): it is never a tool for the assistant, Hands or an agent |

A file without an ABOUT block, a `summary` or a `risk` is not a command, nor is
one that changes something without `undo`, and `./test/run lint` fails.

## How a word becomes a command

```
takumi                       the groups a person can use
takumi <group>               the commands in a group (also with -h, when the group is no command itself)
takumi <group> <name> -h     help, from the ABOUT block
takumi --manifest            every command that is not hidden, as JSON (the Palette, Intent)
takumi --manifest <group>/<name>…   only those, for a caller in a hurry (Kata)
takumi --complete [group]    words for shell completion
```

`takumi <group> <name>` looks for `commands/<group>/<name>`; when the second
word is not a command of the group, `commands/<group>/main` runs with it as an
argument (`takumi install docker`). Either way the router reads no other
command's ABOUT block: running a command costs one look in the folder.
Help, the listings, aliases and the manifest read every block. A group or
a name is only ever lowercase letters, digits and hyphens, so a word never
reaches outside `commands/`.

On the setup disc (where `/etc/takumi/live` is) the router first asks
`setup_live_refuse` (`lib/setup.sh`) whether the command needs an installed
Takumi (updates, rooms, backups, firmware, hibernating, the lock, …); such a
command says why and exits 0 without running ([iso.md](iso.md)).

The router looks for commands in `TAKUMI_COMMANDS`, a list of folders joined
by `:` where the first that has a command wins, then in the `commands/` next
to `bin/takumi` (a checkout), then in `/usr/lib/takumi/commands`. The tests put
a folder of fakes first (`TAKUMI_COMMANDS="$t/commands:$repo/commands"`), so a
command that calls `takumi notice` reaches the fake.

A command reads its libraries, migrations, config and themes from its own tree
first (`../../lib` beside it, in a checkout), then from `/usr/share/takumi`.
Installed, a command lives in `/usr/lib/takumi/commands`, where its own tree
has no `lib`, so it reads `/usr/share/takumi/lib`; a checkout run on an
installed Takumi uses its own files, never the installed ones.

## Installed

```
/usr/bin/takumi                 the router
/usr/bin/tk                     a link to it
/usr/lib/takumi/commands/       every command, and groups.tsv
```

Two commands are also named by path, where only a path will do: sudo's
password helper is `/usr/lib/takumi/commands/approve/askpass`
([approvals.md](approvals.md)), and the setup disc lets its live user run
`/usr/lib/takumi/commands/setup/install` as root and nothing else
([setup.md](setup.md)).

## Groups

| Group | For |
|---|---|
| `update`, `rollback`, `room` | updates into a new room (how many wait, prepared on the charger: [updates.md](updates.md)), going back, the rooms themselves, carrying today's changes into a prepared room, restore points, freeing up space: [atomic-rooms.md](atomic-rooms.md), [updates.md](updates.md) |
| `theme`, `phase` | themes and the time of day, a theme from a picture, the browsers and the prompt in its colours: [phase-themes.md](phase-themes.md), [look.md](look.md) |
| `font`, `about` | the interface and code fonts, more from Arch; this computer's model, memory, disk and graphics: [look.md](look.md) |
| `hardware` | what is in this computer, what works, and the fixes it needs, as data, and Thunderbolt docks waiting for permission: [hardware.md](hardware.md) |
| `clock`, `remind`, `timer`, `weather` | the time zone and other cities, reminders, timers and the weather in Today: [time.md](time.md) |
| `firewall`, `vpn` | the firewall and which apps others may reach; VPNs and Tailscale: [firewall.md](firewall.md), [vpn.md](vpn.md) |
| `printer`, `scan`, `drive` | printers, scanning into Documents, USB drives and cards, writing disk images, disk health, OneDrive, Google Drive and Dropbox as folders: [printing.md](printing.md), [drives.md](drives.md) |
| `backup`, `phone`, `share` | hourly encrypted backups, your phone through KDE Connect, sending nearby through LocalSend, making photos and videos smaller to send: [backup.md](backup.md), [sharing.md](sharing.md) |
| `dev`, `agent` | languages, containers, Git and GitHub; coding agents in a terminal: [development.md](development.md) |
| `switch` | Bluetooth, Wi-Fi, night light, do not disturb, the touchpad, the screen reader, pointer size, sticky keys, high contrast, zoom, animations ([accessibility.md](accessibility.md)), glass ([look.md](look.md)), your day on the empty desktop (`horizon`, [earlier.md](earlier.md#the-horizon)); `state` (hidden) is what Quick settings shows |
| `wifi` | list, join, forget, share, a hotspot, sign in: [wifi.md](wifi.md) |
| `dns` | who looks up names: each network, or a provider on all of them: [wifi.md](wifi.md#who-looks-up-names) |
| `bluetooth` | connect, disconnect, pair, forget (hidden: reached through the Palette's rows): [bluetooth.md](bluetooth.md) |
| `audio` | output, input, volume, an app's volume, the microphone, which player the media keys control, quality, speaker tuning: [sound.md](sound.md); hidden: `open` the Audio Deck window, `deck` and `level` what it reads ([deck.md](deck.md)) |
| `display` | brightness, size, turn, arrange (beside, above, below), the laptop screen off, mode, night light, text size: [display.md](display.md) |
| `power` | shut down, restart, sleep, hibernate, the lid, the battery's charge limit, log out, profiles, idle times, staying awake: [power.md](power.md), [laptop-keys.md](laptop-keys.md) |
| `screen` | screenshot, mark up, recording with sound, microphone and camera, colour, text, codes, remote help: [capture.md](capture.md); what a screen share in a call shows: [sharing.md](sharing.md) |
| `pdf` | signing a PDF with your signature, drawn or typed once: [documents.md](documents.md) |
| `video` | trimming a video, recording yourself with the camera: [capture.md](capture.md) |
| `window` | tabs, workspace names, apps that always open on one, the hot corners; `act` (hidden) is what a window's menu in the Core does: [the-strip.md](the-strip.md), [shell.md](shell.md) |
| `voice` | dictation on this computer, talking to Takumi, spoken replies: [dictation.md](dictation.md), [voice.md](voice.md) |
| `clipboard` | the history's keep, paste, type and clear: [palette.md](palette.md) |
| `palette` | the Palette's providers: [palette.md](palette.md) |
| `app` | apps: get from Flathub (the Shelf), remove, the default for each kind, web apps, Windows programs, apps that open at login, force quit or restart an app, close all windows: [apps.md](apps.md), [harmony-keys.md](harmony-keys.md) |
| `install` | optional software: Windows in a box, Steam and games ([gaming.md](gaming.md)), coding agents |
| `keys` | Harmony on or off, keyboard layouts and input methods, the keyboard light, the pointer, touchpad and key repeat, the top row, Alt and Super swapped, a drawing tablet's screen: [harmony-keys.md](harmony-keys.md), [laptop-keys.md](laptop-keys.md) |
| `language` | the language apps speak, and how dates and numbers are written: [languages.md](languages.md) |
| `password` | your password, for logging in, the Lock and the encrypted disk at once: [security.md](security.md) |
| `security` | unlocking with your finger, Secure Boot with this computer's own keys; `finger-ready` (hidden) guards the finger for sudo: [security.md](security.md) |
| `intent` | the assistant on Claude, OpenAI or a model on this computer: [intent.md](intent.md) |
| `hands` | the assistant working the computer with you, live: start, stop, tell, go on, its pointer's speed, how it waits before what cannot be taken back, its own engine and key: [hands.md](hands.md) |
| `model` | models on this computer for the assistant: which fit its memory and card, `get`, `use`, `remove`: [intent.md](intent.md#a-model-on-this-computer) |
| `system` | the system beneath the desktop: the kernel at a glance, services (the system's and yours) and one service, the journal, modules, kernel settings; start, stop, restart, enable, disable and set, each approved first and put back by `takumi intent undo`: [system.md](system.md) |
| `doctor` | check the computer and fix what is safe, restart Wi-Fi, Bluetooth, sound or the desktop, test the internet's speed: [doctor.md](doctor.md) |
| `firmware` | firmware through fwupd: [firmware.md](firmware.md) |
| `settings` | `reset`: Takumi's settings back, all or one app's, keeping what you chose; `erase`: erase this computer and start like new ([setup.md](setup.md)) |
| `migrate` | bring this home up to date: [migrations.md](migrations.md) |
| `lock`, `debug`, `version` | lock the screen, collect a report, why an app quit ([notifications.md](notifications.md)), print the version |
| `disk` | a new recovery code for the encrypted disk, opening it with the security chip: [encryption.md](encryption.md), [security.md](security.md) |
| `approve`, `greeter`, `mcp`, `notice`, `session`, `setup`, `vm` | hidden: the password helper, the login screen, Takumi's commands as MCP tools for Claude Code ([intent.md](intent.md)), notices in the Core, the session, the setup disc ([setup.md](setup.md)), the VM's screen |

## A new command

1. Pick the group (or a new one, with its line in `commands/groups.tsv`).
2. Write `commands/<group>/<name>`: the ABOUT block, then `set -euo pipefail`.
   Call other commands as `takumi <group> <name>`; find Takumi's files under
   `/usr/share/takumi`, then beside the checkout (`"$here/../../themes"`).
3. `chmod +x` it and run `./test/run lint router`.

### Earlier

`earlier`: your day as a timeline ([earlier.md](earlier.md)). `open` (at a
moment: "yesterday 3pm"; `--files`), `restore` (a version beside the file,
never over it), `reopen` (your windows as they stood at a moment), `apps` (app
history on, off, forgotten); hidden: `day`, `index`, `copy`, `app`, `file`,
`record`, `horizon`, `desks`.

<!-- Capture Studio -->
`studio` is Capture Studio: `open` the window, `list` the library, `blur` faces
and numbers in a copy, `copy`, `text`, `show`, `trim`, `delete` (to the Trash)
and `faces` (the face finder): [capture.md](capture.md#capture-studio).

## Ask and routines

| Group | For |
|---|---|
| `ask`, `routine` | Ask, the assistant as a window (`open`, hidden); routines kept from it: keep, run, schedule, pause, resume, a step's asking, remove, and the Palette's Routines row: [routines.md](routines.md). Never tools for a model |

## Kata

| Group | For |
|---|---|
| `kata` | Plans and simple apps in plain lines, plus multi-file QML projects with local assets. The window uses hidden `build` and `project` commands for drafting and review. `build --request` and `build --reply` exchange project drafts with a separate coding agent. See [Kata](kata.md) for `new`, `check`, `show`, `run`, `undo`, `list`, `words`, `keep` (what an app remembers), `pin`, `unpin`, `open` and `read` (hidden). `run` and `undo` are never tools for a model |

## Move in

| Group | For |
|---|---|
| `movein` | moving in from an old Mac or Windows computer: where its files are, what to bring, a copy that never replaces a file and carries on after a stop, bookmarks and passwords for Firefox, Wi-Fi networks, apps matched to the Shelf: [movein.md](movein.md) |

<!-- Computer Health -->
## Computer Health

| Group | For |
|---|---|
| `health` | how this computer is, in words or as JSON; `report` writes a health report to send someone helping; hidden: `open` the window (at a part), `disks` asks the disks and keeps the answer, `space` what fills the disk: [health.md](health.md) |

<!-- Phone -->
## Phone

| Group | For |
|---|---|
| `phone` | also the Phone window: `open` (hidden; on a section), `texts` (the window on Messages; `--json` for the conversations), `reply`, `notifications` (and dismissing), `photos` (the camera; `--setup` installs sshfs), `copy` (into Pictures, never over a file), `clipboard both-ways`, `feature` (hidden: what the phone shares here): [phone.md](phone.md) |

<!-- Focus -->
## Focus

| Group | For |
|---|---|
| `focus` | a work session in one press: `start`, `quiet` (do not disturb for an hour), `end`; hidden: `open` the window, `pause`, `resume`, `note` (what you got done), `state` and `week` (JSON), `ring` (asked by `takumi remind fire`), `draft` (the assistant's line), `kind` (list, apps, save, remove): [focus.md](focus.md) |
| `people` | the people you keep; hidden: `open` the window (at a person, or `--where` on the map), `list` (JSON), `save` (JSON on standard input), `remove`, `pin`, `export` and `import` (vCard), `email`, `copy`, `photo`: [people.md](people.md) |
| `vault` | logins, sign-in codes and new passwords: `generate`, `key`, `export`, `import`; hidden: `open` the window, `list` and `codes` (JSON), `show`, `copy`, `save`, `add-code`, `remove`, `scan`, `clip`: [vault.md](vault.md) |
| `calendar` | your days: `add` (an event in a sentence), `import` and `export` (iCalendar), `subscribe`, `unsubscribe`, `refresh` (the calendars you follow); hidden: `open` the window (on a page, at a day), `list` (JSON), `save` (JSON on standard input), `remove`, `arm` (alerts as reminders): [calendar.md](calendar.md) |
| `notes` | somewhere to write a thing down, kept as plain files: `add` (the words after it, or what is piped in); hidden: `open` the window (at a note), `list` and `find` (JSON), `show`, `save` (JSON on standard input), `remove` (to the Trash), `pin`, `files`: [notes.md](notes.md) |
| `grid` | tables that work themselves out, kept as plain files: `list`, `new` (a row for each argument, cells parted by a bar), `show`, `set`, `clear`, `insert`, `delete`, `sort`, `style`, `headings`, `rename`, `import` (CSV, TSV), `export` (.csv, .ods); hidden: `open` the window (at a table or a file), `remove` (to the Trash), `back` (what Undo runs), `serve` what the window asks: [grid.md](grid.md) |
| `workshop` | every coding agent at work, live; hidden: `open` the window (at its worlds or its pages), `watch` what it reads (JSON lines): [workshop.md](workshop.md) |
| `connections` | where this computer is talking to right now, by program and country, and what on it is listening (`--json`); hidden: `open` the window |
| `pulse` | what this computer is doing right now, program by program (`--json`); `quit <id> [--force]` asks a program to quit or ends it; hidden: `open` the window, `watch` what it reads: [pulse.md](pulse.md) |
| `drop` | hand files to a phone that scans a code, and take files back, on your own network (`--minutes`); `stop` closes it; hidden: `open` the window, `serve` what it reads, `add` more files: [drop.md](drop.md) |
| `files` | your folders in a window of Takumi's own (`takumi files [folder or file]`), and from the command line `list` (JSON), `open` (`--with` another app), `trash`, `restore`, `rename`, `folder`, `copy` and `move` (`--json`), `paste`, `keep`, `unpack` and `zip` (archives), `empty --yes` (the Trash, for good); hidden: `watch`, `places`, `peek`, `with` what the window reads, `clip`: [files.md](files.md) |
| `radio` | live stations from everywhere: with words, find one by name or genre and play it; `find`, `near` (`--json`), `play <id>`, `pause`, `stop`, `keep <id> [--forget]`; hidden: `open` the window, `now` what it reads, `world`: [radio.md](radio.md) |

<!-- Sketch -->
## Sketch

| Group | For |
|---|---|
| `sketch` | Sketch, a canvas for quick notes, diagrams and signatures; all hidden, the window is the way in: `open` (on a sketch), `list`, `render` (a picture or a PDF, `--transparent`), `copy`, `save` (png or pdf), `send` (phone or nearby), `stamp` (into a PDF through the Core), `signature` (`--replace`): [sketch.md](sketch.md). `pdf stamp` puts a drawing into a PDF: [documents.md](documents.md#a-drawing-instead-of-the-signature) |
