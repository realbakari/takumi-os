# takumi doctor

"Something is wrong" is a sentence people type. `takumi doctor` (the Palette
row "Check this computer", found by "doctor", "fix", "broken", "slow",
"something is wrong") looks at what usually is, and says what needs you. In the
Core it is a conversation: one note per check, then one sentence; at a terminal
it prints the same lines.

![Something is wrong](screens/doctor.jpg)

| Command | Does |
|---|---|
| `takumi doctor` | looks, and changes nothing |
| `takumi doctor fix` | mends what is safe, looks again, and says "fixed" only of what the second look finds mended |
| `takumi doctor explain [id]` | since when, what may be behind it, what to do; without an id, lists them |
| `takumi doctor ignore [id] [--stop]` | hides a finding until it changes; without an id, lists the hidden ones |
| `takumi doctor --json` | the same for a program |

Each check answers with one of four: **fine**, **worth knowing** (nothing you
have to do), **needs you**, or **could not be checked**. The last is never told
as fine: "Nothing wrong was found, but 1 check could not run".

| Check (its id) | Needs you | Worth knowing | `fix` tries |
|---|---|---|---|
| Internet (`internet`) | Wi-Fi off, a sign-in page, a network that does not answer, no network | | switches Wi-Fi on |
| The keyboard for your password (`keyboard`) | the first keyboard has no Latin letters, so the password cannot be typed at the start or on the Lock | | puts US English in front (password) |
| Sound (`sound`) | no output, no sound card | muted | restarts the sound service |
| Space (`storage`) | under 8 GB on the emptier of the system's disk and your home's: an update needs that much | filled by 2 GB and 3% of the disk or more in about a week (`storage-week`) | removes old downloaded packages (password) |
| The disk itself (`disk-errors`) | Btrfs counted errors | | |
| A USB drive or card plugged in (`drive:<disk>`) | The kernel could not read a place on it since the start, or found its folders damaged | | |
| Updates (`updates`) | more than 30 days ago | | |
| A restart (`restart`) | the running kernel's modules are gone | | |
| Services (`service:<system or user>:<name>`) | each one that failed, and each that restarted ten times or more and has not held for ten minutes since | | |
| Phone (`phone`) | paired, but KDE Connect is not in this system (a room older than the pairing, or KDE Connect removed) | | |
| Clock (`clock`) | not set to follow the internet | follows it, and has not heard from it yet | sets it to (password) |
| Battery (`battery:<name>`) | under 70% of new | | |
| Memory (`memory`) | under a tenth left and programs waiting for it | | |
| Settings files (`settings-files`) | an update left another version beside one (`.pacnew`, `.pacsave`): the first by name, and `pacdiff` to compare. pam's `faillock.conf`, which Takumi changes itself, is merged for you ([security.md](security.md)) | | |
| The desktop (`desktop`) | | its engine was made for another version of Qt | |
| Backups (`backups`) | the last one failed, or is over a week old | off, or none yet | |
| This computer (`hardware`) | fixes this room lacks, missing firmware ([hardware.md](hardware.md)) | a known problem with no fix yet | |
| Secure Boot (`secure-boot`) | set up here but off, or modules that cannot load ([security.md](security.md#secure-boot)) | | |

The sentence names the most pressing first: what can cost you files, then what is
in the way, then the rest.

## What it remembers

Everything stays on this computer, in `~/.local/state/takumi`: the last report
(`doctor.txt`, which the Palette's "Last check" opens; `doctor.json`, with when
each finding was first seen) and `disk-history.tsv`, a line a day of how full the
disk is (written by `takumi health watch`, the last 200 kept). The disk is
compared with the day nearest a week ago. It makes no guess of when the disk will
be full.

**What changed shortly before.** For a service that failed, it looks for one thing:
the package it belongs to changed after the service last started well, and at most a
day before it first failed. Then it says so, and that it may be a coincidence. An
update counts from the first start of the room it was made in. In any doubt it
says nothing, and it never says "because".

**What you hid** is in `~/.config/takumi/doctor-ignored`, and each check says how
many there are. A finding comes back by itself when it changes: another file,
another error, a battery five points lower, a disk that filled by twice as much.
Too little space is never hidden. Only you can hide one: no model is offered it,
and an agent or a routine that runs it is refused. That is a guard against
mistakes, not a wall: a program running as you can write that file.

## For a program

`takumi doctor --json` prints one object: `version` (1), `now`, `summary`, how many
`needs`, `worthKnowing`, `unsure` and `ignored`, the ids that are `fine`, and up to
ten `findings`, with `more` for how many were left out. A finding has `id`, `state`
(`needs`, `know`, `unsure`), `sentence`, `firstSeen`, `fix` (whether `takumi doctor
fix` can try), `ignored`, `evidence` and `relatedChange` (`package` and `when`, or
null). Network names, file names and what follows the `@` of a service's name are
left out. Exit status: 0 it looked, whatever it found · 1 jq or a library is
missing · 2 usage.

## In Computer Health

[Computer Health](health.md) shows every part of the computer with its state in words
and its numbers. When something there needs you, its one prominent action, **Fix
what’s safe**, runs `takumi doctor fix` in the window as a conversation, listing each
note as a step and ending on the same sentence; a password it needs is asked by the
Core. The window reads every part again when it ends.

## Restarting one thing

When one thing stops working, a row restarts just that, in the Core, and
says what it did in one sentence. "fix" or "restart" lists all five; "no
sound", "wifi not working", "bluetooth not working" or "touchpad stuck" finds
the one.

| Row | What happens | Said |
|---|---|---|
| Restart Wi-Fi | the wireless card's driver module, found through `/sys/class/net/<card>/device/driver/module`, is unloaded and loaded again with the modules that hold it (iwlmvm on iwlwifi) through `modprobe`, then `nmcli radio wifi on`; a driver built into the kernel, or one too busy to unload, restarts NetworkManager instead. Asks for the password | "Wi-Fi restarted (its driver was reloaded) and joined Corner Café" |
| Restart Bluetooth | `bluetooth.service` is restarted (asks for the password), then each paired device you trusted is connected again | "Bluetooth restarted; AirPods connected again" |
| Restart sound | your `pipewire`, `pipewire-pulse` and `wireplumber` services | "Sound restarted and plays on Built-in Audio; an app that was playing may need to start again" |
| Restart the touchpad | the touchpad (the input device named so, else the first pointer moved on a surface that is not a mouse) is let go by its own driver and taken again: its device's name written to `/sys/bus/<bus>/drivers/<driver>/unbind`, then `bind` ([sysfs: binding](https://docs.kernel.org/driver-api/driver-model/binding.html)). Only that device: a keyboard, a touchscreen or another device on the same driver (`hid-multitouch`, `psmouse`) is not touched, as unloading the module would. Asks for the password | "The touchpad restarted (hid-multitouch); the keyboard and the rest were left as they were" |
| Restart the desktop | `takumi-shell.service`, the Core, the Sky and the Lock, without ending the session; apps stay open | "The desktop is restarting; it is back in a moment, with your apps still open" (said first: the Core is what restarts) |

```
takumi doctor restart <wifi|bluetooth|sound|touchpad|desktop>
```

Exit status: 0 done · 2 usage · 3 nothing here to restart (no Wi-Fi card,
Bluetooth not set up, no touchpad, no takumi-shell.service) · 1 it did not come back.

## The internet's speed

"speed" or "internet slow" finds "Test the internet speed"
(`takumi doctor speed`). In the Core it notes each step and ends with one
sentence: "Download 94 Mbit/s · Upload 21 Mbit/s · 18 ms". It takes about
20 seconds.

It uses curl alone, against Cloudflare's speed test
(`speed.cloudflare.com/__down` and `/__up`), so nothing is installed:
librespeed-cli is only in the AUR, and Arch's `speedtest-cli` reaches
Ookla's servers through an interface Ookla does not document. The time an answer takes is the quickest of
five connections. Download and upload each fetch or send 25 MB at a time
for about 10 seconds, and the speed is what moved over the time it took.
The last result is kept in `~/.local/state/takumi/speed.txt`, and the
Palette shows it as "Last speed test: …"; Enter tests again. Exit status:
0 measured · 1 the internet did not answer.

## Testing

`test/doctor` runs every case against a fake computer: the checks, that looking
changes nothing, that what could not be looked at is never fine, that a fix which
did not help is not called one, what is remembered, linked and hidden, the
restarts against a fake `/sys/class/net` (`TAKUMI_NET_SYS`), sudo, modprobe,
NetworkManager, BlueZ and PipeWire, and the speed test against a fake curl
(`TAKUMI_SPEED_URL`, `TAKUMI_SPEED_SECONDS`).

## When the desktop and Qt disagree

Check for a normal update first. If the diagnostic still reports a mismatch,
run `takumi doctor rebuild` from a terminal in the room you want to repair.
It leaves matching installations alone. It supports Quickshell 0.3.2-1
and its local rebuild 0.3.2-1.1. A later official package release takes
precedence over that rebuild. Other releases require a new review.

The repair uses the [upstream build](https://quickshell.org/docs/guide/install-setup/)
with a pinned source checksum. Allow time and disk space for compilation.
The package manager asks before installing build tools and again before
replacing the engine in the current room. Build tools stay as dependencies.
The command tests the new binary against the installed Qt before replacement
and verifies the installed binary afterward. Restart to load the new engine.
Normal updates never wait on a local build.
