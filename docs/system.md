# The system

`takumi system` is the system beneath the desktop: the kernel, its settings
and modules, systemd's services and the journal. It is how Ask reaches all of
it ([intent.md](intent.md)). Its reads run at once. Each change waits for your
approval, says first what puts it back, and goes through `sudo` for the
system's own services and settings. It never hands out a root shell.

Processes are Pulse's ([pulse.md](pulse.md)): `takumi pulse` lists them
program by program, and `takumi pulse quit` asks one to quit.

## Looking (risk 0)

| Command | What it says |
|---|---|
| `takumi system [--json]` | the kernel's release, how long it has run, the load on its cores, memory in use, services stopped by a failure (the system's and yours), how many errors this boot wrote in the journal, and the kernel's taint marks in words |
| `takumi system services [--user\|--system] [--all\|--failed] [--json] [<words>]` | the services that run or failed, the system's then yours, failed first, and which start by themselves. `--all` adds the stopped ones. Words keep the ones whose name or description has every word |
| `takumi system service <name> [--user\|--system] [--json]` | one service: running since when, its process and memory, whether it starts by itself, why it stopped, and its last eight lines in the journal |
| `takumi system logs [<service>] [--user] [--errors\|--warnings] [--kernel] [--since <when>] [--boot <0\|-1\|…>] [--lines <n>] [--find <words>] [--json]` | the journal through `journalctl -o json`: by default the last 40 lines of this boot (500 at most). A service of yours is read from your own journal |
| `takumi system modules [--json] [<words>]` | `/proc/modules`: each module's size and what uses it. "wifi" also finds the wireless drivers by what they hold (`cfg80211`, `mac80211`) |
| `takumi system settings [--json] [<name>\|<words>]` | `/proc/sys`, as `sysctl` reads it. With no argument it shows the settings people change most, `vm.swappiness` and the like. A whole name shows that one; words show every readable setting with all of them in its name (80 at most) |

A name without a kind is a service: `bluetooth` is `bluetooth.service`. The
system's services are looked for first, then yours. A journal line with a
password, a token, a key, an Authorization header or a Wi-Fi passphrase in
it is replaced whole, by the same rule as `takumi debug`.

## Changing (approved first)

| Command | Risk | What puts it back |
|---|---|---|
| `takumi system start <name> [--user\|--system]` | 1 | `takumi system stop`, noted only when it was stopped |
| `takumi system stop <name> […]` | 1 | `takumi system start`, noted only when it ran |
| `takumi system restart <name> […]` | 1 | nothing (`undo: never`) |
| `takumi system enable <name> […]` | 1 | `takumi system disable`, noted only when it did not start by itself |
| `takumi system disable <name> […]` | 1 | `takumi system enable`, noted only when it did |
| `takumi system set <name> <value>` | 2 | `takumi system set <name> <old value>` |

Each of them is a conversation (`lib/core.sh`, `converse: yes`). A change to
the system's services, or to a kernel setting, asks for your password through
the Core's approval ([approvals.md](approvals.md)). Your own services need no
password. Each command notes its inverse with `undo_note` before it changes
anything (`undo: said`, [commands.md](commands.md)). A change that would
change nothing, such as starting a service that already runs, says so and
leaves nothing to put back. `takumi intent undo` and Ask's **Undo** then take
the change back ([intent.md](intent.md#undo)).

Some things are never done:

- The services that keep a session alive are never stopped, restarted or
  turned off: the bus, the login manager, the journal, polkit, udev, the login
  screen (`greetd`), your systemd (`user@…`), the desktop
  (`takumi-shell.service`) and its portal. Targets, slices and scopes are
  refused too. Starting one is always allowed.
- `enable` refuses a service that is static, indirect or generated, because
  something else starts it, and says which.
- `set` lasts only until the computer restarts, so a wrong value never
  outlives one. It refuses any setting that names a program the kernel runs
  as root: `kernel.core_pattern`, `kernel.modprobe`, `kernel.poweroff_cmd`,
  `kernel.hotplug`, `kernel.usermodehelper.*`. Changing one of those would be
  a root shell. A value has only letters, digits, spaces and `_ . : , / + -`.
  A setting that cannot be read is not changed, because it could not be put
  back.

## In Ask

The reads are tools like any other risk 0 command, and Ask's instant command
runs them by name: "services", "logs", "system" and "modules" run at once.

A conversation that ran `takumi system` or `takumi system service <name>`
draws a live reading under its answer (`shell/apps/Ask/SystemReading.js`,
drawn by `Reading.qml`), the way a health reading is drawn:

- **The system:** the kernel's release, how long it has run, the load, memory
  in use and errors this boot as figures, and **Restart** for a service that
  failed. It is red only when a service failed.
- **A service:** its state, since when, its memory, and **Restart**,
  **Stop** or **Start**, and starting by itself or not.

A verb runs through `takumi intent run --pressed`. Your press is the
approval, so the run goes into the transcript as approved, with the line that
puts it back, and the conversation's **Undo** offers it.

## Files

`commands/system/*`, `lib/system.sh`, `shell/apps/Ask/SystemReading.js`.
They are checked by `test/system` (fake `/proc`, `systemctl`, `journalctl`,
`sudo` and `sysctl`), `test/intent` (`--pressed`) and `test/routines`
(the reading and the instant names).
