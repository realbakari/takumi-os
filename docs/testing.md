# Testing

`./test/run` runs every suite; `./test/run router themes` runs only the
suites named. It needs bash, and optionally `shellcheck`, `jq`, `node`,
`qmllint`, `kdl` tooling and `everystate`; missing optional tools are reported, not failed.
Where `timeout` is installed, a suite still running after ten minutes fails
by name and the rest go on. `TAKUMI_TEST_TRACE="firewall"` traces the suites it
names (`bash -x`, into a file), and one that runs out of time prints the last
forty lines it ran. CI traces firewall, Vault and Drop on macOS. Each
suite makes a home of its own and clears the `XDG_*` folder variables, so
nothing it writes reaches yours. The suites also pass inside an installed Takumi
(the VM): a check that takes a fake away to test "not installed" first hides
the real tool with `hide_tools` (`test/hide.sh`, which replaces each folder on
`PATH` that holds the tool with links to everything else in it), and paths
outside the home that a command touches can be pointed elsewhere
(`TAKUMI_SETUP_VAR`, `TAKUMI_VM_MARK` and the like).

| Script | Checks |
|---|---|
| `test/lint` | `bash -n` on every script, shellcheck when present; `bin/` holds only the router, every command in `commands/` is executable with an ABOUT block that has a summary and a risk tier and, when it changes something, says how it goes back, every group has its line in `commands/groups.tsv`, and every `takumi <group> <name>` a script, unit, bind or the shell runs exists |
| `test/call` | `lib/call.sh`: every value a command sends the shell or an open app arrives whole (a list, brackets, a leading dash), an unanswered call fails, and an app that cannot load says so instead of "open" |
| `test/router` | `takumi --manifest` parses as JSON, every command has `risk`, every command file actually routes, a dir named first in `TAKUMI_COMMANDS` wins, no word runs a path, the list starts no process for each command, in German it has the same commands, help for a group lists it, and in Latvian every letter is a letter |
| `test/themes` | every `themes/*/theme.toml` has the full palette, every colour is `#rrggbb`, phases only override known keys; every theme renders in every phase, and its Qt colours (three lists of 22, `#ffrrggbb`) and KDE colours are well formed, with selected text on the accent and body text at 4.5:1 or better; every app in `install/packages/desktop.txt` and `install/shelf.tsv` has a row in `default/app-faces/apps.tsv`, only Takumi's own apps have a drawn icon (another maker's keeps its own), every icon is shapes and gradients on the 64 grid, and every icon renders to well-formed SVG in every theme and phase with its tile, object and spark at 3:1 |
| `test/templates` | every `{{token}}` (and `{{token:bare}}`) in `default/app-colours/` is a palette key, and every theme renders a foot file that foot reads (`[colors-dark]`, `RRGGBB`); qt6ct's and qt5ct's settings carry the colours, your fonts and GTK's icon theme, yours stay yours, and kdeglobals keeps your groups |
| `test/qml` | every style token, theme role, icon and component the QML uses exists, every file that uses a part from `shell/Parts` imports that folder, and every glyph a row or a command names; every screen keeps the shared rules (`test/ui-rules.py`: one text renderer, one typing field, pages a finger can move, red and amber words in the inks that can be read, what is off at one strength, centred paragraphs, a panel no taller than the screen, a drawing's fill made from a colour and not from what the canvas hands back, the text size and colours read before the first frame, every control within reach of the keyboard or saying which keys do the same, a page that follows them, one soft end for what scrolls, one caret and one selection colour); every place an app's icon is drawn uses `shell/Parts/AppIcon.qml`, which never paints over a logo; `qmllint` (found in PATH or where Qt keeps it) fails it on any QML syntax error; under node, `test/sources.js` runs the parts of `shell/Sources/` that act on what processes and niri send |
| `test/parts` | the parts every page is made of (`shell/Parts`), really used, off screen, by Qt's own test runner (`test/parts.qml`), and Hands' row in the Core and its drawing (`test/hands-row.qml`): a finger moves a page, throws it and stops it, taps, and held still asks as the right button does; the wheel and a mouse's slow press; where the caret goes, a secret forgotten, a number kept a number; a list chosen from by keys and by letter; a centred paragraph never ends in one stray word and is measured once; what Tab reaches comes into sight and nothing moves under a press; a window asks for no more than the screen has; numbers, sizes and percents as each language writes them; a message in the Core whole, on one line or as title over detail, its buttons inside it on any screen; and none of it draws a frame while nobody touches it. Then whole pages with their own models (`test/pages.qml`), worked by the keys alone: Calendar, Earlier, Audio Deck and Calculator. Quickshell is stood in for by `test/standins.py`, which also answers the commands a page runs. Skipped where `qmltestrunner` is missing |
| `test/rooms-model` | the rooms model (`docs/models/Rooms.tla`) checked with `everystate`, a TLA+ checker: every property in `Rooms.cfg` holds, and any counterexample kept in `docs/models/findings/` still turns up; skipped without everystate ([models/README.md](models/README.md)) |
| `test/kata` | Kata, Takumi's own small language ([kata.md](kata.md)), against a fake screen, sound, radio and windows: what each line becomes and touches; limits held through words of your own and branches that would not run; every kind of mistake with its line, code and fix, and 60 files of nonsense in which no line is passed over; a run that is shown, asked, done and put back; a step that fails, a stop halfway, a thing somebody changed since; an agent asked in the Core whatever flags it gives; an app's window worked off screen where Quickshell is there; a command that says what it touches says no less than the commands it calls; an app that remembers, with six changes at once and none lost, words with shell in them, and Undo press by press; a Kata with its limits taken out fails; and the skill for agents and the katas printed in the docs, against the language itself (`./test/kata --write` writes the skill's words and errors) |
| `test/logic` | the shell's pure logic under node, the same files the QML imports: the Palette's ranking (`shell/Look/Rank.js`: a title the query starts beats a keyword it only starts, "power" puts Power rows above an app whose keywords hold "powerpoint", a picked row gains 0.05, Intent's row takes no boost) and the day's arc (`shell/Look/Arc.js`: dawn and night start on the horizon, halfway between them is the top); skipped without node |
| `test/boot` | the splash's files are all there, and the login screen's copy of the splash (its colours, the mark's and the line's size and place, the same three sizes) and the console's night match the theme and the images it was drawn from; a room's signed image carries the quiet start's options |
| `test/splash` | the boot screen drawn by plymouth itself in a virtual X screen, as root, in Arch's container in CI: the splash, the line asking for the password, typed dots, checking, a wrong password in red and the German word, by the pixels they change, and plymouth ran the script without an error; the pictures are kept with the run. Skipped where plymouth, Xvfb or root are missing |
| `test/wifi` | Wi-Fi against a fake `nmcli`: odd network names, the rows the Core shows, every exit code of `takumi wifi join`, that no password reaches any command's arguments, the Palette's word matching, and sign-in pages: two networks, the window of its own, Tailscale paused and put back ([wifi.md](wifi.md)) |
| `test/approvals` | `takumi approve askpass` against a fake shell: the answer comes back for sudo, Esc refuses, the why reaches the Core, the FIFO is private and removed ([approvals.md](approvals.md)) |
| `test/bluetooth` | Bluetooth against a fake `bluetoothctl`: rows in order with the battery, names find devices, forgetting asks, pairing asks whether the code matches ([bluetooth.md](bluetooth.md)) |
| `test/earlier` | the earlier rows against a written history: newest first, only when asked, today's in the empty Palette |
| `test/horizon` | the Horizon's commands against a fake niri: the day without titles, how the windows stood, windows brought back and opened again, an agent's change undone by its time ([earlier.md](earlier.md#the-horizon)) |
| `test/earlier-app` | Earlier, the day as a timeline, against fake restic, cliphist, niri, wl-copy, qs and systemd: the backups read once, a day from every source, words for a time, a version restored beside the file and never over it, app history and its privacy, the Palette's moments ([earlier.md](earlier.md)) |
| `test/doctor` | `takumi doctor` against a fake computer: the one sentence, looking that changes nothing, fixes said only when they helped, what could not be checked, what is remembered, linked to an update and hidden ([doctor.md](doctor.md)) |
| `test/intent` | the assistant against fake `claude`, `curl` and `secret-tool`: the plan's shape on every engine, risk 0 running and risk 1 and 2 asked once, the MCP server's handshake and tools, and no key in any command's arguments or log ([intent.md](intent.md)) |
| `test/changes` | one Undo for the day ([undo.md](undo.md#one-list-for-the-day)): a command runs as it would alone, what is written down and what is not, one line a thing, nothing put back that was changed since, undo and again, Earlier, the Palette, an agent's permissions that lapse, 14 days, Forget |
| `test/undo` | how changes go back ([undo.md](undo.md)): the labels read the same by bash and by the cards, every sentence a sentence, every way back a command that is there, and every promise proved by a suite (`goes_back`, `test/goes-back.sh`: run, undone, every file compared) |
| `test/iso` | the setup disc without building it: what each architecture carries, the live initramfs hook, the live system's own files, the boot partition's place, signing with a key given ([iso.md](iso.md)) |
| `test/setup` | the setup disc's commands against fake tools: guesses, keyboards, places, disks, a whole encrypted install, the answers it refuses before erasing, and a new recovery code, the language and the network's place, an install for someone else, the first start (owner prepare, apply) and erasing ([setup.md](setup.md), [encryption.md](encryption.md)) |
| `test/palette` | finding your way: the empty Palette's Settings and Help rows, the settings by topic, and the guide put in at install ([palette.md](palette.md)) |
| `test/guide` | the guide: every page by the rules (length, words, links, keys and commands that exist), every "try" through the real Palette, what a question finds, and its commands ([writing-the-guide.md](writing-the-guide.md)) |
| `test/appmenu` | the app you are in, in the Palette: a `.desktop` file's actions run from their Exec line, a GTK app's menu bar and actions on the session bus, a dbusmenu tree, all against a fake `busctl` ([palette.md](palette.md#the-app-you-are-in)) |
| `test/firmware` | firmware against a fake fwupd: only on the charger, never during an update, one question naming every device ([firmware.md](firmware.md)) |
| `test/sound` | sound against fake PipeWire, playerctl and systemd: outputs and inputs, the microphone, which player the media keys control, the two qualities, speaker tunings ([sound.md](sound.md)) |
| `test/power` | power against a fake laptop: the battery's history, hibernation set up and undone, the lid, the charge limit, the keyboard light, the touchpad, the microphone light ([power.md](power.md), [laptop-keys.md](laptop-keys.md)) |
| `test/security` | sign-in against fake sudo, cryptsetup, fprintd and sbctl: changing the password for the account and the disk together, fingerprints, Secure Boot (every kept room made into one signed image before the keys go in, the doctor on modules built here), the security chip, the login keyring following the password, ten tries (faillock.conf) ([security.md](security.md)) |
| `test/system` | the system's defaults against a fake iw, boltd and sysfs: oomd and the apps' slice, the desktop last in the kernel's order, open files, Wi-Fi power saving on the charger, Thunderbolt docks allowed in the Core, the polkit rule ([tuning.md](tuning.md), [wifi.md](wifi.md), [hardware.md](hardware.md)) |
| `test/capture` | capture against fake recorders, sound, camera, niri and satty: what a recording asks, the sound mixed for both, the camera bubble, marking up, recording yourself through the shell or ffmpeg and "Stop recording" ([capture.md](capture.md)) |
| `test/pdf` | signing a PDF against fake Python, the signature pad, the chooser and ImageMagick: which PDF is offered, the signature drawn, typed or kept, the page and corner, the copy beside the original; with pikepdf at hand, real pages, turned ones too ([documents.md](documents.md)) |
| `test/video` | trimming a video against fake ffmpeg, ffprobe and Files: times as people say them, asked again when wrong, copied on a keyframe and re-encoded (said) when not ([capture.md](capture.md)) |
| `test/studio` | Capture Studio against fake ImageMagick, ffmpeg, tesseract, OpenCV, gio and wl-copy: the library and its small pictures, the parts found to blur and the copy beside the picture, copying, the Trash only for captures, trimming through the Core ([capture.md](capture.md#capture-studio)) |
| `test/health` | Computer Health against a fake computer: a battery and its months, hwmon sensors and fans, `/proc` with processes, df, lsblk, findmnt, ufw, Secure Boot, a backup's record, updates and pacman's log, smartctl through `takumi drive health`; the report with and without serial numbers; the Palette rows ([health.md](health.md)) |
| `test/people` | People in a home of its own, against a small zone table and fake wl-copy, xdg-open and Takumi's file chooser: a person kept from standard input into a file that is theirs alone, the old file moved out of Takumi's checkout, a file that is not a list never written over, the time zone from the city, birthdays (29 February, without a year, today), vCard 4.0 out and 3.0 and 4.0 in and back again (RFC 6350), an import that doubles no one, the Palette's rows, a photo (set from a file, refused when it is not a picture or too large, replaced, taken off, gone with the person, the list's `photo`, mode 600, inside a vCard and back with a real PNG); under node, the window's finding, its telling of the time, a person's initials and a photo's address ([people.md](people.md)) |
| `test/notes` | Notes in a home of its own, against fake gio, qs and xdg-user-dir: a note from words and from standard input, the file's name for awkward titles, the list's order and wording, a new first line renaming the file without loss and never over another note, a save refused when the file changed underneath, finding with accents and several words, pins kept apart from the note, the Trash through gio and by hand, an id that tries to leave the folder, another folder in notes.toml, what is not a note left alone, the Palette's rows, no text of a note in any argument; under node, the order the window does things in ([notes.md](notes.md)) |
| `test/grid` | Grid in a home of its own, against fake gio, qs and xdg-user-dir: the engine alone (what is typed, what formulas answer and why they do not, what inserting, sorting, moving and filling do to them, two sides at work in one table, twelve commands at once), the window's own keys and names under node, every change put back by the line it said, names that try to leave the folder, a file that is no table, CSV and .ods, another folder, the Palette's rows ([grid.md](grid.md)) |
| `test/ledger` | the ledger over a made-up day of every agent (a coding agent, Ask, a routine, Hands): nothing counted twice, each way to narrow it, what can be put back, secrets and colours an agent wrote kept off your terminal, and no line wider than 40, 56, 100 and 200 columns ([development.md](development.md)) |
| `test/workshop` | the Workshop in a home and temporary folders of its own: the window's own sums under node, what agents' tools say read into files, lines and test counts with secrets left out, the lines put into their settings and taken out byte for byte, a session from its hooks to its end, whose a temporary file is and when nobody knows, files cleared, a setting and a folder put back, and, where Qt's qmake6 is, the world built and its own checks run ([workshop.md](workshop.md)) |
| `test/calendar` | Calendar in a home of its own, against fake systemd, curl, locale and Quickshell and a fake `takumi people list`: an event kept from standard input into a file that is its owner's alone, all day and timed, every repeat across a month's end, 29 February, the 31st, until-dates, an event at its hour through the change to summer time, one day of a series taken out, iCalendar in (RFC 5545, a hand-written file) and out and back again, a calendar followed from a file and from an address that is never in an argument, a file that is not a list of events never written over, reminders and birthdays among the days, an event in a sentence, alerts set, moved, cancelled and set again, the Palette's rows, and that the window asks only its commands and works out no date ([calendar.md](calendar.md)) |
| `test/connections` | Connections against fake ss, geoiplookup and timedatectl: sockets read into where they go and what they are for, the country from the table on this disk, here from zone.tab, listeners, no country table, and that nothing is asked of anyone ([connections.md](connections.md)) |
| `test/deck` | the Audio Deck against a fake PipeWire, playerctl and pw-record: each app that plays with the output its links reach, who hears the microphone, a stream that only watches an output left out, the players, sound not running, the level as peak and root mean square (where od takes -w), and that the window runs only `takumi audio` |
| `test/pulse` | Pulse against a fake /proc looked at twice: processes gathered into the program that started them, what runs in a terminal kept as itself, the processor between two looks, memory, what waited, disk and network a second, names from desktop entries and Takumi's windows, quitting only what is yours and never the desktop, and that the window runs only `takumi pulse` |
| `test/drop` | Drop with its page really opened on the loopback: nothing answered without the key, files only by number, a file added while open, arrivals under safe names and never over another, too much refused, every event said, closing when asked and when its opener is gone, the firewall's entry, and that the window runs only `takumi` |
| `test/files` | Files in a home of its own: the listing's kinds, sizes, hidden items and links to nothing, watching a folder change and go, the Trash by the freedesktop.org specification with awkward names escaped, putting back into a taken name and a folder that has gone, renames and new folders never over another, copy and move with every event said and never into themselves, the side's places, kept folders, peeking at text, languages named and coloured as Linguist does, zips made and archives taken out never over another and nothing left by one that cannot be read, emptying the Trash only with --yes, Open With's apps in order, GNOME Files hidden unless you wrote its entry, that the window runs only `takumi` commands that exist with no literal sizes or colours and words through Words, the app entry, icon and default, and the migration ([files.md](files.md)) |
| `test/radio` | Radio against a fake directory on the loopback and a fake mpv: the time zone's country asked for, stations placed by their own place or their country's middle, lists kept an hour, name and genre both searched, playing tells the directory and starts mpv as Radio, what plays read back, pause, keep and forget, stop, and that the window runs only `takumi` (the playing checks need `setsid`, so they run on Linux) |
| `test/models` | models on this computer against a fake Ollama, a fake `/proc/meminfo` and a fake `nvidia-smi`: which fit and which is suggested on five computers, the download asked about and said as progress, use and delete, and the assistant acting through a tool call on the local engine with no key sent |
| `test/voice` | dictation against a fake recorder, model and keyboard: setting it up, listening, typing what was said ([dictation.md](dictation.md)) |
| `test/companion` | talking to Takumi against a fake recorder, model, voice and shell: a held key told from a tap, the Core's ear, spoken replies and their install ([voice.md](voice.md)) |
| `test/keys` | keyboards against a fake localed, sudo, niri and fcitx5: adding and removing layouts, the password's keyboard everywhere, input methods, the pointer, touchpad and key repeat, the top row, Alt and Super swapped, force quit and closing every window ([harmony-keys.md](harmony-keys.md)) |
| `test/language` | the language against fake glibc, localed, sudo and pacman: names in their own words, formats apart, the apps' language packs, and whether Takumi speaks the language too ([languages.md](languages.md)) |
| `test/words` | Takumi's own words (`lib/words.sh`, `shell/Look/Words.js`): a sentence looked up, English when one is missing, placeholders filled, each shipped language's plurals, the language from the locale, the compiled copy kept in parts and remade, with every sentence found in its part, the shell's rules matching the commands' under node; every catalogue well formed, its keys sentences the code still says, its placeholders the English ones; the setup screens, the login screen and the Lock with no sentence written outside `Words`; every short message in the Core said through `words` or whole, and every Palette row that is a whole sentence in the catalogues (`test/said.py` reads both out of the commands); days named in the language whatever the formats are; and a count of what is still English (`TAKUMI_WORDS_LIST=1` lists it) ([languages.md](languages.md)) |
| `test/blank` | a monitor that stays blank: not seen, dark, or sent a picture it does not show; the watcher that lights a dark one ([display.md](display.md#a-monitor-that-stays-blank)) |
| `test/hardware` | hardware as data against fake computers: what each finds, the fixes a room gets and loses, missing firmware ([hardware.md](hardware.md)) |
| `test/time` | the clock, reminders, timers and the weather against fake timedated, systemd, curl and NetworkManager ([time.md](time.md)) |
| `test/updates` | how many updates wait and preparing one on the charger, against fake checkupdates, NetworkManager and systemd ([updates.md](updates.md)) |
| `test/recovery` | freeing up space, restore points, update failures said in words, a room's entry written in a slot of its own and renamed into place, a room as one signed image (its own subvolume inside, rollback, prune, nothing signed without the key), a staged room whose try is over marked failed, one app's settings back, against fake pacman, sudo, df, gio and rooms ([updates.md](updates.md), [atomic-rooms.md](atomic-rooms.md)) |
| `test/notices` | the notice queue, crash notices and the window keys, the queue's keys, links in a message, the marks for dictation, timers and remote help, CoreState's own functions run against fake notifications ([notifications.md](notifications.md)) |
| `test/a11y` | the screen reader, pointer size, sticky keys, high contrast, zoom and animations against fake Orca, gsettings, sudo, keyd and the shell ([accessibility.md](accessibility.md)) |
| `test/apps` | default apps, web apps, removing apps, Windows programs and games against fakes ([apps.md](apps.md)) |
| `test/dev` | languages through mise, containers, Git and GitHub, coding agents against fakes ([development.md](development.md)) |
| `test/agent-stop` | one stop for every agent against a fake process list, systemd and cgroup files: frozen, let go on and ended by the right file, agents started by hand found with what they started, also what they let go, and nothing else, a command that ends meanwhile, a waiting question answered no, grants ended, none started while stopped, an agent refused `go` and `end`, neither offered to a model, and what it says when it cannot be sure ([development.md](development.md#stopping-every-agent)) |
| `test/backup` | backups against fake restic, rclone, udisks2 and a fake keyring: the key card, the hour, a disk away ([backup.md](backup.md)) |
| `test/share` | sending nearby and the phone against fake LocalSend and KDE Connect, and making photos and videos smaller ([sharing.md](sharing.md)) |
| `test/firewall` | the firewall against a fake ufw: allowing an app, the note it keeps, the profiles, remote help opening and closing it ([firewall.md](firewall.md)) |
| `test/vpn` | VPN files, connecting and Tailscale against fake nmcli and tailscale ([vpn.md](vpn.md)) |
| `test/printer` | printers and scanners against fake CUPS and SANE: setting up without a driver, the states in words ([printing.md](printing.md)) |
| `test/drives` | USB drives against a fake udisks: open, eject, erase asked twice, writing a disk image only after its name is typed, disk health in words, clouds as folders ([drives.md](drives.md)) |
| `test/look` | a theme from a picture readable in every phase, fonts, the browsers and the prompt ([look.md](look.md)) |
| `test/window` | tabs, workspace names, apps that open on one, hot corners, a tablet's screen, what a screen share shows, glass, the Windows rows, and the niri settings they rely on, read against niri 26.04's rules; where niri is installed (the VM), `niri validate` reads the whole home config ([the-strip.md](the-strip.md), [sharing.md](sharing.md)) |
| `test/vm` | not a check: boots the real desktop in QEMU, see [vm.md](vm.md) |
| `test/budgets` | not in `test/run`: times and an idle check against a running VM, see below |

Tests run on any machine, including this one, because none of them need
Arch, niri or Quickshell: they check the contract between files, not the
runtime. Runtime behaviour is checked by hand in the VM ([vm.md](vm.md)):
boot, log in, the Palette, rooms, and Wi-Fi on simulated radios
(`test/vm wifi`).

## Continuous integration

`.github/workflows/test.yml` runs `./test/run` on every pull request and on
every push to `main`, twice: on Linux with bash 5, shellcheck and jq, and on
macOS with the bash 3.2 macOS ships, jq from Homebrew and `timeout` (a link to
coreutils' `gtimeout`, which Takumi's commands need and every Arch system
has), so a script that only works in one bash fails there. A branch with no
pull request is not tested; opening one starts it, and a newer push to it stops
the run before. A job that hangs stops after 30 minutes.

On each system four runners share the suites, with `./test/run --parallel --part 1/4`
through `4/4`. Each runner starts up to two suites at a time, longest first.
Drop, Models and Radio share one worker when in the same part because they
open local test servers. A failure still lets the remaining suites run and
fails the job. Omit `--parallel` for a serial run with live output.
Which suites a part holds is worked out from how long each takes
(`seconds` in `test/run`), so a new suite is in one of them without being
listed anywhere else, and `test/lint` checks that the parts the workflow names
hold every suite exactly once. To see one, or to run on your computer what a
red part ran:

```bash
./test/run --part 2/4 --list
./test/run --parallel --part 2/4
```

Both runners have node, so `test/logic` and the shell's script checks in
`test/qml` run. A second job installs Qt 6's `qmllint`
(`qt6-declarative-dev-tools`) and runs `./test/run qml`, which
fails on QML syntax errors only. Given every file at once, qmllint has once
called a good line wrong, so a file it names is read again by itself before
the check fails. `test/parts` runs in Arch's container, on the
Qt that Takumi itself runs on. CI needs no secrets and no VM.

When every job has passed on a push to `main`, a last one, `stable`, moves the
branch `stable` to that commit (`.github/stable.sh`, forward only): that is
the version computers take ([updates.md](updates.md#tested-or-the-newest)).
It is the only job that may write to the repository. If GitHub refuses, the
job fails and prints the one command to run by hand.

## Budgets in the VM

`test/budgets` measures the real desktop, so it needs a VM booted with
`test/vm run` and someone logged in ([vm.md](vm.md)). It reaches the VM as
`test/vm` does (`TAKUMI_VM_DIR`, `TAKUMI_VM_SSH_PORT`,
`TAKUMI_VM_MONITOR_PORT`) and times everything inside it, so ssh's own delay
is not counted.

```bash
test/budgets          # the times, then the idle check
test/budgets times    # only the times
test/budgets idle     # only the idle check
```

| Measures | From | Until | Budget |
|---|---|---|---|
| the Palette | `qs -c takumi ipc call core toggle` | niri lists the `takumi-core` layer taking the keyboard, which Quickshell commits with the open Core's first frame | 300 ms |
| a theme switch | `takumi theme set <name>` | it returns and `palette.toml` has changed (it calls the shell's reload; the redraw itself cannot be seen from outside) | 1500 ms |
| the lock | `qs -c takumi ipc call lock lock` | `loginctl` reports the session locked | 500 ms |

The Palette and the theme are the median of three tries, the lock one try.
When there is no signal to wait for (an older niri without `niri msg
layers`, or a session that never reports itself locked), the line says so
and the time is the call's own round trip. The theme switches to
`TAKUMI_BUDGET_THEME` (ember, or ion when ember is in use) and back. After
the lock, the VM's password is typed on its screen to unlock it.

Budgets are for a recent Apple Silicon Mac. A slower host gets more time:

    factor  = max(1, calibration / TAKUMI_BUDGET_REF_MS)
    allowed = budget × factor

where calibration is the fastest of three runs of a fixed bash loop in the
VM (300 000 additions) and `TAKUMI_BUDGET_REF_MS`, 500 by default, is about
what that loop takes on that Mac. A fast host never narrows a budget.

The idle check closes the Core, waits five seconds, then for 60 seconds
(`TAKUMI_IDLE_SECONDS`) lists the shell's child processes every 200 ms and
counts each new one. The budget is what `shell/Sources/Poll.qml` implies:
its one `sh` every 30 seconds while its PipeWire and NetworkManager watchers
run, 2 a minute, or every 10 seconds when neither runs, 6 a minute; nothing
else in the shell starts a process on a timer while the Core is closed. The
check reads the interval from `Poll.qml`, so changing it moves the budget,
and allows the window's share rounded up plus one for a refresh that lands
on both of its edges: 3 in 60 seconds with the watchers. A new timer that
starts processes shows up as a failure. The count is a floor: a process
that starts and ends between two samples is missed, and one started with
`execDetached` is not the shell's child.

Over the same seconds it reads the processor time of niri and of the shell. A
desktop nobody touches draws nothing ([shell.md](shell.md), Motion), so each
stays under 5% of one core; in the VM, which draws on the CPU, both are at 0.
One thing that moves without end, however small, has the whole screen drawn
sixty times a second and takes several cores here.

## Selection and profile photos

The selection job uses PySide6 Essentials 6.9.3 and Pillow. From the root run
`python3 test/selection.py` for an offscreen Qt window with the production
Sky, theme gallery, app grid and profile bar. It samples intermediate frames,
reverses preview replies, switches motion settings, pages by keyboard and
checks confirmation before removal. It also resizes an app window, checks
Ask tabs at normal and large text sizes and exercises the window controls.
The Ask replay checks visible answer pixels at 1× and 2×, searches history, copies an answer, edits a draft and checks
that a decision arriving during search can be declined from the keyboard.
Linux CI runs `dbus-run-session -- /usr/bin/python3 test/files-desktop.py` with PyGObject.
It starts the three Files services (Show in Folder, the file chooser, quick preview) and substitutes a recording window for Quickshell. The Qt
suite exercises the chooser separately, including cancellation of an overwrite.

Files checks include a two-line name, its size, folder feedback, menu placement
and keyboard selection across grid and list views.
Quickshell services are simulated (`test/standins.py`, shared with
`test/parts`). Dragging and resizing through the compositor still need checking
in a desktop session.
`./test/run avatar` exercises the chooser entry point in a temporary home
and uses Pillow for real orientation, crop, metadata and failed decode checks.
