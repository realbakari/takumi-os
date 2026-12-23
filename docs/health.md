# Computer Health

"Is my computer ok?" is a question people ask. Computer Health answers it in
one window, from what Takumi already knows: one sentence for the whole
computer, then each part of it in words, with its real numbers and what can
be done. Type `health`, `is my computer ok`, `battery health` or `what's
slow` in the Palette; the app row is **Computer Health**
(`default/applications/takumi-health.desktop`), and `takumi health open
[area]` opens it at one part.

## What it shows

At the top, one sentence: **All good**, **1 thing needs you** or **3 things
need you**, and under it the first of them ("Backups: Backups are off: …"),
what failed before what waits. Beside it is the one prominent action: **Fix
what's safe** when something needs you, which runs [takumi doctor fix](doctor.md)
in the window and lists each step as it is taken; **Look again** when nothing
does. **Health report**, at the right of the window's bar, writes a text
file to send to someone helping (below).

Then the computer, drawn part by part, a row each: the drawing, a line to the
part's name, and its state in a few words on the right. The rows run from
outside the computer to inside it and out again. **Updates** is an arrow coming
in, with a mark for each update that waits. **Security** is the lid of the
case, with a stud for each check: full when on, hollow when off, a dash where
the computer has none. Inside the case are **Memory and processor** (a cell per
core with how busy it is risen inside, and a bar as full as memory),
**Temperatures and fans** (a tube per sensor as full as its heat against its
limit, a wheel per fan), **Battery** (a cell holding its charge, with a tick at
what it holds against new), **Storage** (a bar as full as the disk) and
**Drives** (a block per disk as wide as its size, a circle in one that spins).
**Backups** is an arrow out to another disk. Every mark is a reading
`takumi health --json` gave (`shell/apps/Health/Vessel.qml` runs nothing); a
part that reports nothing, a backup never made and a disk never asked are drawn
in dashes, never with a made-up level.

In a wider or taller window the drawing grows, wider up to a limit and each row
taller, and the words on the right stay one column a person can read; the
chosen part's detail keeps to a measure and does not stretch. With less room (under 980 points, as on a 1366
by 768 laptop) the drawing and the lines to the names narrow, so both still stand side by side. A window too
narrow for both (under 820) shows them one at a time: the parts the whole width, scrolling when they do not
fit, and a part pressed, or Enter on the one the arrows chose, shows its own words with **All parts** (or Esc)
to go back. Opened at one part, by a message or a Palette row, it shows that part. The window goes no smaller than
480 by 600, where the sentence, every part's row and a part's own words all fit; on a screen with less room
than that, it takes what the screen has and its page moves.

Grey means fine. Amber on a part's drawing, its line and its words (with a
small dot) means it waits on you; red means something failed (a backup that did
not finish, a disk that is failing), and nothing else is in colour. The case
takes the colour security has. The figures of the chosen part roll to their new
value a digit at a time (`shell/Parts/Roll.qml`). Choosing a row shows the part:

| Part | Fine | Waits on you | Failed | What can be done |
|---|---|---|---|---|
| Battery | "The battery holds 80% of what it did when new", the charge, what it holds full against new in Wh, its cycles, and a line of its health over the months | under 70%, as `takumi doctor` says | | **Stop charging at 80%**, **Charge to full once**, or while it is lifted once **Keep it at 80% now** ([power.md](power.md)) |
| Storage | free of the whole disk, a bar of used against free, and what fills it: your folders, the Trash, apps' caches, Flatpak apps, downloaded updates, the six biggest | under 8 GB (updates cannot be prepared), under 5 GB | | **Free up space** (`takumi update clean`), **See what fills it** (Disk Usage Analyzer), **Open** on each folder |
| Updates | how many wait and the ones people know by name, when it last updated, the system you are on, and what going back would start | a new system ready to restart into, more than 30 days without an update | | **Update**, **Restart now**, **Look for updates**, **Go back** (`takumi rollback`, explained first) |
| Backups | when, where and how much ([backup.md](backup.md)) | off, not yet, more than a week ago, the disk not plugged in | the last backup did not finish | **Back up now**, **Get files back**, **Set up backups** |
| Security | the firewall, disk encryption, Secure Boot and the screen lock, each in words | the firewall off, or on only until a restart; a screen that never locks by itself | | **Turn on** ([firewall.md](firewall.md)), **Lock after 10 minutes**, **Set up Secure Boot** ([security.md](security.md)) |
| Temperatures and fans | each chip's warmest sensor, named for what it is ("The processor", "The disk"), with its limit, and each fan in rpm | within 5 °C of a chip's own limit, or 95 °C without one | | |
| Memory and processor | how busy the processor is, memory used of all of it, swap, and what uses the most right now, five of each | memory nearly full (under a tenth available) | | |
| Drives | each disk inside, its size, and what it said of its health when last asked ([drives.md](drives.md)) | wearing out | failing | **Ask the disks** (asks for your password) |

An unencrypted disk and Secure Boot off are said, with what can be done, but
are not counted as needing you: neither is a fault, and encryption is chosen
when Takumi is installed. A computer without a battery, without sensors (a
virtual machine, some desktops) or whose disks were never asked says so in
words, in grey.

The disk running low is the one thing that comes to you without the window
open: `takumi-health-watch.timer`, started with the session, runs `takumi
health watch` every ten minutes. Under 5 GB free the Core says "The disk is
nearly full", with how much is left; under 1 GB it says it once more ("Only
819 MB free · Apps cannot save soon"). A press on either opens this window at
Storage. Each level speaks once, and both are forgotten only when 6 GB are
free again, so a disk wavering at the edge does not repeat itself; a restart
forgets them too. The emptiest of `/` and your home counts, when they are
apart.

A verb that is a conversation ([commands.md](commands.md), `converse`) runs
in place of the part: its steps listed as they come, a question with **Yes,
go ahead** and **No** when it asks one, its last word, and **Done**. A
password is asked by the Core, over every window, never in this one. When
it ends, every part is read again.

## How it works

`takumi health --json [area...]` prints everything the window draws, from
`lib/health.sh`; without `--json` it prints the same in words. Nothing it
reads needs a password:

| Part | Read from |
|---|---|
| Battery | `/sys/class/power_supply` through `power_cell_json` and `power_battery` (`lib/power.sh`), and `~/.local/state/takumi/battery-health.tsv` |
| Storage | `df -Pk /`; what fills it is `takumi health space` (`du`, a few seconds on a full home, so the window asks once when it opens and after a verb) |
| Updates | `~/.local/state/takumi/updates.json` (`takumi update check`), the room in use and the rooms' state in `/var/lib/takumi/state` (`lib/rooms.sh`); when it last updated is when the room in use was made ready, or the last upgrade in `/var/log/pacman.log` if that is newer (an update's own log stays inside its room) |
| Backups | `takumi backup status --json` |
| Security | `/etc/ufw/ufw.conf` and ufw's unit (`lib/firewall.sh`), `findmnt` and `lsblk -s` for a LUKS mapping under `/`, the firmware's `SecureBoot` and `SetupMode` variables (`lib/security.sh`), the lock times in `~/.config/takumi/power.toml` |
| Temperatures and fans | `/sys/class/hwmon/*`: `name`, `temp*_input`, `temp*_label`, `temp*_crit`, `temp*_max`, `fan*_input` ([the kernel's hwmon interface](https://docs.kernel.org/hwmon/sysfs-interface.html)) |
| Memory and processor | `/proc/meminfo`, `/proc/stat` and every `/proc/<pid>/stat`, read twice: how much processor time each used between the two looks, as a share of all of it; a browser's many processes are one app |
| Drives | `lsblk` for the disks inside (USB drives, cards, and zram, loop, ram and nbd devices left out), and `~/.local/state/takumi/health/drives.json`, what `takumi health disks` kept of `takumi drive health --json` |

All of it is said in your language ([languages.md](languages.md)), the JSON
too: every sentence, unit and date. Three things stay English in the JSON, a
part's `title`, a figure's `label` and what a verb says (`text`), because the
window finds things by them; the window and the terminal say those in the
language as they show them. What is kept of the disks is the verdict and the
figures (how worn, how many hours), so an answer from before you changed the
language is said in the new one.

The window asks every part again each minute, and memory, the processor and
temperatures every four seconds while one of them is on show. The first look
at the processor is the last one when it was within half a minute (kept in
`$XDG_RUNTIME_DIR/takumi-health/procs`), else one taken half a second
before. Nothing moves when the numbers change: figures are tabular, so they
keep their width.

### The battery over the months

`takumi power battery`, which `takumi-battery.timer` runs every two minutes,
writes one line a day (none within 20 hours of the last) to
`~/.local/state/takumi/battery-health.tsv`:

```
<epoch seconds>	<Wh full now>	<Wh when new>	<health %>	<cycles, or -1>
```

Two years are kept; once the oldest line is a month past that, the file is cut
back. A battery that does not say what it held new writes nothing. The window
draws health over time, oldest to now, with a hairline at what it held new and
a fainter one at 70%; with fewer than two lines it says the line fills in
over the coming weeks.

## The report

**Health report** (`takumi health report [--serials] [--to <file>]`) writes
`~/Documents/Computer health <date>.txt` (the home folder when there is no
Documents) and prints its path. It is in your language, and holds the day and
time it was written, the computer and its parts (`takumi about`, without its
disk line, so the disk's size is said once, by Storage), every part in words,
and the last check (`~/.local/state/takumi/doctor.txt`). Left out: your name
and the computer's (replaced by "(name left out)" wherever a command said
them), network names, where backups go, and every serial number. **Include
serial numbers** (`--serials`) adds the computer's, when it can be read without
root, and each disk's, for a warranty claim. It writes only inside the home
folder.

## Commands

```
takumi health [--json] [battery|storage|updates|backups|security|heat|load|drives...]
takumi health open [area]          the window, at that part (hidden: the app row opens it)
takumi health report [--serials] [--to <file>]
takumi health disks                ask the disks, keep the answer (hidden; asks for the password)
takumi health space                what fills the disk, as JSON (hidden)
takumi health watch                warn once when the disk runs low (hidden; its timer runs it)
```

Exit status: 0 · 1 a library or the window is missing · 2 usage. `takumi
health disks` exits as `takumi drive health` does.

## The window

`shell/apps/health.qml` with its parts in `shell/apps/Health/`: the state
(`HealthState.qml`), a conversation (`shell/apps/Shared/Conversation.qml`, shared with Updates), the list's rows
(`AreaRow.qml`), the part on show (`Detail.qml`), a verb at work
(`RunView.qml`), the report's sheet (`ReportSheet.qml`), and its own sizes
(`Sizes.qml`). Its title is "Computer Health", the app entry's name, which is
how the Core finds its name and face (`default/app-faces/takumi-health.svg`).
Open already, `takumi health open battery` calls `qs -p … ipc call health go
battery` and brings it to the front through niri. Up and Down move between
parts at once; Esc closes the report or a finished verb; Ctrl+W closes the
window.

Ctrl+R checks the computer and disk space again. A failed first check offers
**Look again** and retries each minute. A failed refresh keeps the previous
readings and timestamp visible with a warning until a complete check succeeds.
The report sheet (`Parts/Sheet.qml`, the shell's one sheet) blocks interaction with the readings
behind it; a press beside it closes it, as Esc does.

## Testing

`test/health` runs against a fake computer: a battery and its months, hwmon
sensors and fans, `/proc` with processes, `df`, `lsblk`, `findmnt`, ufw's
files, Secure Boot's variables, a backup's record, `updates.json` and pacman's
log, and `smartctl` through `takumi drive health` and a fake `sudo`; the
report, with and without serial numbers; and the Palette rows.
