# Power

Power lives in the Core. Type "power" (or "battery", "lid", "hibernate",
"awake", "lock", "sleep") and the Palette lists the mode, the battery,
staying awake, when the computer locks and sleeps, what closing the lid
does, and hibernation. Shut down, restart, sleep and log out are rows of
their own.

In Quick settings' four ways to stop, holding Alt turns **Restart** into
**Restart into firmware settings**: the computer closes every app and starts
once in its own setup (UEFI), for the boot order, Secure Boot or
virtualisation, without hunting for the setup key as it starts. It shows only
where the computer can do it: logind says so (`CanRebootToFirmwareSetup` in
[org.freedesktop.login1](https://www.freedesktop.org/software/systemd/man/latest/org.freedesktop.login1.html)),
or, failing an answer, the firmware's `OsIndicationsSupported` variable has
its "boot to firmware UI" bit. Restart, firmware restart, Shut down and Log out each need two distinct presses.
Holding the key counts once. Moving focus away or switching the Alt modifier
clears the pending confirmation.

## What you see

- The battery, on a laptop: "Battery 83% · On battery · 2 h 10 min left",
  "Charging", or "Full, plugged in". A battery held at 80% says "Charging
  to 80%", then "Plugged in · kept at 80% so it lasts".
- The modes this computer offers: "Power saver" (longer battery, a little
  slower), "Balanced", "Performance" (fastest, louder and warmer). The one
  in use says so.
- "Stay awake for an hour": no lock and no sleep, for a film or a
  presentation. Then the row reads "Awake until 14:30 · Enter to stop".
- "Kept awake by Chromium · Video Wake Lock", while an app asks the screen to
  stay on (a video in a browser, a presentation, a game). The Core at rest
  shows the cup and says "Kept awake by Chromium" with its other marks. When
  the app lets go, or quits, the screen locks and sleeps as usual again.
- "Lock the screen after 10 min" and "Sleep after 30 min", for the power
  source you are on now. Enter asks for the minutes in place; 0 means never.
- On a laptop, what closing the lid does: "Sleep when the lid closes", the
  first choice, "Keep running when the lid closes", which locks the screen
  while music and downloads go on, and, once hibernation is on, "Hibernate
  when the lid closes".
- "Turn on hibernation · uses 16 GB", on a computer that can hibernate. Once
  it is on: "Hibernate", "Sleep, then hibernate after 2 hours" and "Turn off
  hibernation". Asked about hibernation, a computer that cannot hibernate
  says why.
- "Keep the battery at 80%", on a laptop that can hold its battery below
  full. Then the row reads "Battery kept at 80% · Enter charges it to full
  once", and "Let the battery charge to 100%" lifts the limit for good.
  Charging to full once, the row reads "Charging to 100% this once · Back to
  80% when you unplug · Enter keeps it at 80% now".

Changing the lid, sleep, hibernation or the charge limit changes the
computer for everyone who uses it, so the Core asks for your password first.

## On battery and on power

A laptop keeps two of everything: a mode and lock and sleep times for when
it runs on battery, and another set for when it is plugged in. Choosing a
mode or minutes changes the set for the source you are on now, and the
notice says which ("Power saver · used on battery from now on"). Plug in or
unplug and the computer switches sets by itself within two minutes.

The first sets are: power saver, lock after 10 minutes and sleep after 30 on
battery; balanced, lock after 20 minutes and never sleep when plugged in. A
minute untouched on the Lock, the screens turn off, however it came: after no
use, by hand (Super+L) or before sleep; a key or a movement lights them again.
A minute before it
locks, the screensaver comes: the sky over every window with the time and the
date in it, as the Lock draws them, without a field. Any key, press or
movement of the pointer takes it away; it never locks, the Lock does that a
minute later. `takumi switch screensaver off` turns it off, `on` back, `now`
shows it at once. It comes only when the lock comes after two minutes or
more. The screen also locks
just before the computer sleeps, however it goes to sleep.

The lid works the same way with one difference: a choice made on battery
holds when plugged in too, unless plugged in has a choice of its own, and a
choice made while plugged in holds only then. With a second screen
connected, closing the lid never sleeps the computer, whatever the choice.

## Hibernation

Sleep keeps your work in memory, which needs a trickle of power: a laptop
asleep in a bag is empty after a day or two. Hibernation keeps the memory on
the disk and turns the computer off. At the next start everything comes back
as it was, behind the locked screen.

"Turn on hibernation" makes a file as big as the memory, 16 GB on a
computer with 16 GB. It needs that much free space and 8 GB more for
updates, and says so in numbers when the disk is too full. On an encrypted
disk the file is encrypted with everything else: the start asks for your
password, then wakes.

"Sleep, then hibernate after 2 hours" applies to every way of sleeping: the
lid, the minutes after no use, and the Sleep row. Once the computer has
slept that long it hibernates. If hibernation ever stops working, that
sleep stays plain sleep.

"Turn off hibernation" gives the space back, and the lid and sleep choices
that used hibernation go back to sleep.

Hibernation is refused, with the reason, on a computer without Takumi's
disk layout, on a system that Secure Boot has locked down, when the start
options turn hibernation off, and when the computer starts with an initramfs
that cannot wake from it.

## Sleep, hibernation and real laptops

Pressing the physical power button opens the Core on power instead of turning
the computer off at once, so open apps can ask before closing; holding the
button still powers off (`etc/systemd/logind.conf.d/10-takumi-power-key.conf`,
`logind.conf(5)`).

Before sleeping, `/usr/lib/systemd/system-sleep/takumi-sleep` lazy-unmounts
any `gvfsd-fuse` mounts so mounted phones or network shares cannot stall the
kernel's process freezer and abort suspend, and restarts `gvfs-daemon.service`
five seconds after waking for each session whose mount was detached. A transient systemd timer runs the restart under the session UID. Before hibernating, it also turns off keyboard backlights
(`/sys/class/leds/*kbd_backlight*`) so laptop controllers that block S4 while
lit can power off cleanly.

## Hibernation and updates

An update prepares a new system and sets the next start to try it once
([atomic-rooms.md](atomic-rooms.md)). Waking from hibernation is a start
too, and the new system cannot wake what the old one kept in memory. So just
before the computer hibernates, the next start is pointed at the system in
use whenever it would be another one: the update waiting for a restart, or
the usual system when you started an older one by hand. After waking, what
was set before is put back, and the update is tried at the next restart as
planned.

An update prepared before the current start has had its one try already,
even when it never got far enough to say so, and it is not tried again.
Plain sleep changes nothing: if the battery runs out while the computer is
asleep, the next start is a fresh one, and trying the update then is right.

This is `/usr/lib/systemd/system-sleep/takumi-rooms`, which systemd-sleep
runs as root before and after each sleep. It acts on hibernation, hybrid
sleep, and the hibernating part of suspend-then-hibernate
(`SYSTEMD_SLEEP_ACTION`). Before, it sets systemd-boot's one-shot entry to
the running room (`bootctl set-oneshot`) and keeps what it displaced in
`/run/takumi/hibernating`, which survives hibernation with the rest of
memory. After, it sets the one-shot back to the room an update staged during
this start, or removes it. A staged room counts as waiting when its
`staged=` time in `/var/lib/takumi/state` is later than the start of this
boot.

## The battery

At 20% the Core says "Battery at 20% · 1 h 5 min left". At 10% it says
"Battery at 10% · plug in soon", and that one is urgent: do not disturb and a
full-screen window do not hold it, and it stays until you put it away or
plug in. Below 5% it says "Plug in now · 4% left; the computer sleeps at
3%", and at 3% it sleeps, so nothing is lost. With hibernation on it
hibernates instead, which keeps your work even if the battery runs out
completely. If the controller reports 0% while discharging, Takumi reads
it again one second later before recording the level or putting the
computer to sleep. This catches a false zero when waking up.
Each warning shows once per discharge: a battery that reads 19%,
then 21%, then 19% again warns once, and only plugging in starts the
warnings over. A battery that is already below 20% when it is unplugged
warns at the level it is at, not at every level above it.

Type “battery” in the Palette to set a one-time charge reminder. The row
offers 80% or the current charging limit if lower. Once above 80%, it offers
the limit or 100%. You can also choose a target with `takumi power remind 75`.
The battery timer checks every two minutes during this session. A draining
battery on a weak charger does not trigger the reminder. Cancel in the same
row or with `takumi power remind off`. A reminder does not change charging.

Takumi checks all mains, USB and wireless power inputs before choosing the
power profile and idle times or preparing updates. An unused adapter cannot
hide a live USB-C dock. Device-only power supplies are ignored. Both fixed
and programmable charging count as online under the
[kernel power supply interface](https://www.kernel.org/doc/Documentation/ABI/testing/sysfs-class-power).
If no active input is reported, a charging battery still counts as plugged in.
When the battery reading is unavailable, an explicitly disconnected adapter
keeps firmware updates blocked.

A charger too weak for the computer (a phone's, or a thin cable) leaves it
plugged in while the battery still goes down. The battery says so, and the
warnings come as if it were unplugged, with the reason: "Battery at 19% ·
still going down on this charger", "Battery at 9% · the charger is too weak
to keep up", and below 5% "The charger is too weak". Only a charger that
charges starts the warnings over.

A laptop with two batteries (an inside one and a removable one, used one
after the other) is read as one: the percent is the energy left in both, the
time left is both together, and the warnings follow that, so a nearly empty
first battery does not warn while the second is still full. A removable
battery that is taken out does not count. Takumi checks the supply type
and scope so it can read packs called CMB0 and ignore a headset's battery.
The cycle count belongs to the first present system pack. It stays blank
when that pack has no reading, even if another has one.

"Keep the battery at 80%" stops charging at 80% and, where the laptop can
say so, starts again only below 75%. A battery that sits full on a charger
wears out sooner, so this is for a laptop that is mostly plugged in.
Another level is asked for by its number, from 50 to 100: "charge limit 60"
in the Palette, or `takumi power charge-limit 60`. Charging then starts again
five points under it. Some laptops take only a few levels (many ASUS: 60, 80
and 100); one the laptop refuses is said, and nothing changes.

"Charge to full once" is for a long day away from a socket: the battery
charges to 100% now, and the limit comes back by itself the first time the
charger is unplugged. Asked for on battery, it charges to full on the next
charger and comes back when that one is unplugged. A restart or a sleep in
between changes nothing.

## What used the battery

In Quick settings, the battery's words under the title ("83% · about 2 h 10
min left") open the battery's last day in place of the switches; Esc, or the
words again, close it. It shows:

- The percent over the last 24 hours as one line, from "24 h ago" to "Now".
  Stretches on the charger are in the accent, the rest is grey, and the line
  breaks where the computer slept or was off. The last reading is a dot.
- The time on battery since it was unplugged ("On battery since 09:40 · 3 h
  10 min"), asleep included; how long a screen was on in that time ("Screen
  on · 2 h"); the percent used; and the average the computer drew ("Average
  draw · 7.4 W") where the battery reports it. Plugged in again, the same
  figures are for the last time on battery, when it ended within the day
  ("On battery 09:40 to 13:10").
- The last time the computer slept, when it ended within the day: "Asleep
  or off 23:10 to 07:40 · 8 h 30 min", and what that took from the battery
  ("Used while asleep · 3%"), or "On the charger meanwhile" when it was
  plugged in at either end, since then the battery's own loss is not known.
  A shutdown leaves the same gap in the history, so the words say both.
- The battery itself, under a hairline: its health, what it holds full now
  against what it held new ("Health · holds 52.1 of 57.0 Wh · 91%", from
  `energy_full` and `energy_full_design`, or the charge and the battery's
  design voltage), and its charge cycles where the battery counts them (a
  battery that says 0 does not count them, so nothing is shown).
- On a laptop that can hold its battery below full, where charging stops:
  "Charges to 100%" with **Stop at 80%**, "Charging stops at 80%" with
  **Charge to full once** for a long day away from a socket, or "Charging
  to 100% this once · Back to 80% when you unplug" with **Keep at 80% now**.
  Each asks for the
  password in the Core (`takumi power charge-limit`) and says what it did.

Which apps used the most is not shown. The battery reports what the whole
computer draws; the kernel has no figure for one app's share, and a guess
from processor time leaves out the screen, the radios and the graphics
chip, which use most of it. Takumi shows only what it can measure.

`takumi power battery` writes the history, a line every time it runs (every
two minutes while the computer is awake), to
`~/.local/state/takumi/battery-history.tsv`:

```
<epoch seconds>	<percent>	<charging|discharging|full|unknown>	<on|off|->	<watts or ->
```

The screen is `on` when any connected screen is lit, `off` when every one is
dark (a minute after the lock, or the lid closed), from each connector's
`enabled` and `dpms` in `/sys/class/drm`, and `-` when the kernel does not
say. The watts are `power_now`, or `current_now` times `voltage_now`, summed
over the batteries. Seven days are kept: once the oldest line is an hour past
that, the file is cut back, so it is rewritten about once an hour. Once a
day it also notes what the battery holds full, for Computer Health's line of
months (`power_capacity_sample`, `~/.local/state/takumi/battery-health.tsv`,
two years kept: [health.md](health.md#the-battery-over-the-months)). Between
two lines the time counts as the first says; a gap longer than five minutes
is the computer asleep or off. A computer without a battery writes nothing.

`takumi power history` says the figures in words, the last sleep and the
health included; `--json` is what Quick settings draws (`power_history_json`
in `lib/power.sh`, with `slept` and `cell` from `power_cell_json`).

## Commands

```
takumi power profile <power-saver|balanced|performance>
takumi power awake <minutes|stop>
takumi power screensaver --list
takumi switch screensaver [on|off|now]
takumi power when <lock|sleep> [minutes] [battery|power]
takumi power lid <sleep|hibernate|nothing> [on-charger]
takumi power hibernate <on|off|now>
takumi power hibernate-after <hours|never>
takumi power charge-limit <50-100|once>
takumi power history [--json]
takumi power off | restart | sleep | logout
takumi power restart firmware | --can-firmware
```

`restart firmware` is `systemctl reboot --firmware-setup`
([systemctl](https://www.freedesktop.org/software/systemd/man/latest/systemctl.html))
after the apps close; on a computer that cannot it says to press the setup
key as it starts and exits 1. `--can-firmware` answers by its exit status
alone (0 offered, 1 not).

`off`, `restart` and `logout` ask every open window to close first, as its own
close button does (`power_close_apps` in `lib/power.sh`), and wait up to 8
seconds. An app with unsaved work answers in its own window ("Save changes?"):
then nothing goes off. That window comes to the front, the Core says "Text
Editor still open · Save or close it, then shut down again", and the command
exits 3. Run it again once you have answered.

One leaving runs at a time (`power_once`). A second Shut down, Restart or Log
out pressed while one is under way, asking the apps or saying goodbye, joins
it: it exits 0 at once, without asking the apps again or showing the goodbye
twice. The one under way holds `$XDG_RUNTIME_DIR/takumi/leaving` with its
process number until it ends; a mark left by one that died is taken over.

Once the apps have closed, the desktop says goodbye before logind is asked
(`power_go`): the boot splash's picture fades over every screen and holds
about a second ([boot.md](boot.md)). If logind refuses, the picture lifts,
the Core says "This computer could not restart" (or "could not shut down",
"The session could not end") with the refusal's reason, and the command
exits 1. Without a session shell that answers it acts at once.

`takumi power when` without minutes asks for them, in the Core or at a
terminal. `lid` without `on-charger` sets the choice for battery, which
plugged in follows unless it has its own. `lid`, `hibernate on` and `off`,
`hibernate-after` and `charge-limit` are conversations: in the Core they ask
for the password there, at a terminal sudo asks. For scripts, their exit
status says what happened and their last line says it in words:

| Exit | Means |
|---|---|
| 0 | done, or it already was so |
| 1 | not possible on this computer, or a step failed; turning hibernation on puts back what it had changed |
| 2 | the arguments were wrong |
| 3 | the password was not given; nothing changed (`off`, `restart`, `logout`: an app stayed open) |
| 4 | `hibernate on`: not enough free space |
| 5 | hibernation is off (`lid hibernate`, `hibernate-after`, `hibernate now`), or the laptop cannot hold its battery below full (`charge-limit`) |

## How it works

The modes are power-profiles-daemon's, asked over D-Bus (`busctl`; `powerprofilesctl` starts Python for every question, and stays as the way in where the bus does not answer). The battery is
read from `/sys/class/power_supply`: every `BAT*` that is present, summed by
energy (`energy_now` over `energy_full`, or the charge figures) when each
reports it, else their percents averaged; one discharging means the computer
is (`power_battery` in `lib/power.sh`; the Core's mark reads them the same way
in `shell/Sources/Poll.qml`). Your choices live in
`~/.config/takumi/power.toml`, written whole. `takumi-idle.service` runs
`swayidle` with the screensaver, lock, screens-off and sleep times for the
current power source (the screensaver is `qs -c takumi ipc call screensaver
begin`, and `end` when you come back: qs keeps `show` and `listen` for itself; `shell/Sky/Screensaver.qml`, one
overlay a screen, which the Lock coming takes away); it is restarted whenever the source or the minutes change. It also
asks for the screens to light on resume, even without a lid event, and
restores the keyboard light independently ([laptop-keys.md](laptop-keys.md))
and locks the screen when logind asks. `takumi-battery.timer` runs
`takumi power battery` every two minutes for the warnings and the switch
between sets. It keeps the lowest level it has warned about in
`$XDG_RUNTIME_DIR/takumi-battery`, with the power source and the id of the
10% notice, and sets it back when the charger goes in. The 10% warning goes
through the notification server (`notify-send --urgency=critical`), so it is
an urgent message; plugging in closes it (`CloseNotification` over D-Bus).
The others are Takumi's own notices. Staying awake is one background job that
holds a sleep inhibitor (`systemd-inhibit`) for the time; its marker
(`$XDG_RUNTIME_DIR/takumi-awake`) tells the idle watcher, restarted as it
begins and ends, to run without timeouts. Without timeouts `swayidle` still
locks before sleep and when logind asks, so the lid and sleep stay locked.
`swayidle -w` waits for each command it runs, so `takumi lock` returns as soon
as the Lock is on every screen (the Lock writes `$XDG_RUNTIME_DIR/takumi/lock.ready`)
and leaves it running, as `swaylock -f` does; a Lock that never returned would
stop the screens-off and sleep steps behind it. The Lock darkens the screens
itself (`IdleMonitor` in `shell/Lock/Lock.qml`, apps holding the screen awake
not counted), so a lock by hand goes dark too.

Sleep, idle sleep and Hibernate now stop if the lock cannot be confirmed.
A second request during startup waits for the same acknowledgement. The
shell fallback also checks the compositor's secure state. Neither path waits
for a monitor to be plugged in. An external sleep request, such as closing
the lid, is subject to logind's [delay limit](https://man.archlinux.org/man/swayidle.1.en)
for the before-sleep hook.

Apps keep the screen awake in two ways. Those that speak Wayland's idle-inhibit
protocol (Firefox, mpv) are honoured by niri, and `swayidle` never sees the
time pass. Others (Chromium and the browsers built on it, Steam, VLC, LibreOffice
Impress) ask `org.freedesktop.ScreenSaver` on the session bus
([Idle Inhibition Service](https://specifications.freedesktop.org/idle-inhibition-spec/latest/)).
`takumi-screensaver.service` owns that name: `takumi power screensaver` hands
it to a short program in python3 with GObject (`power_screensaver_py` in
`lib/power.sh`; bash cannot hold a D-Bus name), which answers `Inhibit` with a
cookie and `UnInhibit` for the app that holds it, and lets go of every hold an
app had when it leaves the bus. Who holds it is kept in
`$XDG_RUNTIME_DIR/takumi-held` (`<cookie> TAB <app> TAB <why>`); the first hold
and the last one restart the idle watcher, which keeps no timeouts while the
file names anyone, and ask the shell to read its marks again. niri answers for the
screen saver too, and lets another program take the name, so Takumi takes it
over (`RequestName` with replace-existing); niri keeps it only while Takumi's
service is not running. When another program owns the name and will not let
go, it says which one in the journal (its command
line and pid) and exits 3, which the service does not try again
(`RestartPreventExitStatus=3`).

Kept running with the lid closed, the screen locks (logind's `lock`, which
the idle watcher hears), niri turns the built-in screen off, and after a
minute of no use the idle watcher may power every screen off as well. A
screen powered off stays dark until a key or the pointer moves, and opening
the lid is neither, so niri's defaults wake them when the lid opens
(`switch-events { lid-open { spawn "niri" "msg" "action" "power-on-monitors"; } }`
in `defaults.kdl`, [niri: switch events](https://github.com/niri-wm/niri/wiki/Configuration:-Switch-Events)):
the Lock is there at once, waiting for the password or a finger.

What closing the lid does is Takumi's logind drop-in,
`/etc/systemd/logind.conf.d/takumi-lid.conf`, written whole:
`HandleLidSwitch` for battery, `HandleLidSwitchExternalPower` when plugged in
has a choice of its own, and `SleepOperation`. "Sleep" is logind's `sleep`
action, which does what `SleepOperation` says: `suspend`, or
`suspend-then-hibernate suspend` when sleep turns into hibernation, so it
falls back to suspend when hibernation cannot happen. "Keep running" is
`lock`. logind reads the file again when sent `SIGHUP`
([logind.conf](https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html)).
The hours before hibernating are `HibernateDelaySec` in
`/etc/systemd/sleep.conf.d/takumi.conf`
([systemd-sleep.conf](https://www.freedesktop.org/software/systemd/man/latest/systemd-sleep.conf.html)).
Once `takumi-lid.conf` exists, the idle watcher and the Sleep row ask for
`systemctl sleep`, the same sleep as the lid's; before that, `systemctl
suspend`.

Hibernation's file is `/swap/swapfile`, made by `btrfs filesystem
mkswapfile` in a Btrfs subvolume of its own, `@swap`, beside `@rooms` and
`@home` ([Btrfs: swapfile](https://btrfs.readthedocs.io/en/latest/Swapfile.html)).
It cannot live in a room: a subvolume that holds a swapfile in use cannot be
snapshotted, and every update snapshots the room. `/etc/fstab` mounts the
subvolume at `/swap` and turns the file on at every start, both with
`nofail`, so a missing file never stops a start. zram stays first for
everyday swapping. `resume=UUID=` (the Btrfs volume) and `resume_offset=`
(from `btrfs inspect-internal map-swapfile -r`) go into
`/etc/kernel/cmdline`, which every room's boot entry copies, and `takumi room
kernel-sync` rewrites the running room's entry at once. The systemd
initramfs wakes from the file by itself, after it has opened an encrypted
disk. Turning hibernation on runs as root in one step, through `core_sudo`,
and puts back everything it changed when any part fails.

The charge limit is the kernel's `charge_control_end_threshold`, and
`charge_control_start_threshold` where the battery has one
([sysfs-class-power](https://www.kernel.org/doc/Documentation/ABI/testing/sysfs-class-power)).
On batteries that offer `Custom` in `charge_types`, the old numbers can
remain visible while another mode ignores them. Health and the Palette
show the limit as off then. Applying a limit selects and verifies `Custom`.
Removing it restores the previous mode if Takumi changed it. Charging to
full once leaves the mode in place.

The choice is kept in `/var/lib/takumi/charge-limit`, which every room
shares, with the original start threshold and charging mode for each battery.
Reapplying a limit fills in missing values for older installations and
new batteries without replacing any original values.
`takumi-charge-limit.service` sets the limit again at each start and after
waking, because some laptops forget it; `takumi power charge-limit` turns
the service on, and without the file it does nothing.

Charging to full once keeps the limit in the file and adds `once=plugged`
(asked for on the charger) or `once=waiting` (asked for on battery), with
the limit lifted to 100 and each start threshold put back.
`default/udev/80-takumi-charge-once.rules` starts
`takumi-charge-once.service` whenever a charger (a power supply of type
`Mains` or `USB`) is added or changes, and the service runs
`takumi power charge-limit --apply-once` as root: on the charger, `waiting`
becomes `plugged` and the battery charges to full; off it, `plugged` puts
the limit back and removes the line. Without the line it does nothing.
udev only starts the service, since a program udev runs itself must be
quick ([udev](https://www.freedesktop.org/software/systemd/man/latest/udev.html), `RUN`).
`takumi-charge-limit.service`, at each start and after waking, follows the
same line, so a restart while lifted keeps it lifted.

## Not yet

- Systems kept from before hibernation was turned on start without it, and
  turning it off in one system leaves the others' start options as they
  were; they start normally either way.
- Hiding sleep on a computer whose sleep is broken.

## Testing

`test/power` runs on any machine with a fake battery, fake power profiles,
a fake systemd and a fake computer's `/etc`, `/proc` and `/sys` under one
folder, with fake disk tools and a fake sudo: the battery line, a mode kept
per power source, minutes as a conversation, the `swayidle` command for each
source, the 20% and 10% warnings once each per discharge (a reading that
climbs and falls again included) and again after a charge, the 10% one
urgent and closed when plugged in, the 5% warning and sleep at 3%, the
switch when plugged in or out, the battery's history (a line each run,
the screen lit or dark from a fake `/sys/class/drm`, the watts, the time on
battery and with the screen on, the day's points, seven days kept), staying
awake, the lid on battery and plugged in, hibernation turned on and off with
every file it touches, refused with each reason and put back when a step
fails, the screens woken when the lid opens, apps holding the screen awake (no timeouts, the lock before sleep kept,
who in words, the Palette row, the service's unit and its python's methods), restarting into the firmware's
settings (offered by logind's answer or the firmware variable's bit, `--firmware-setup` after the farewell, a
computer that cannot told to use its setup key), sleep then hibernate, the charge limit set, kept and undone, charging
to full once on the charger and on battery with the limit coming back when
the fake charger is unplugged (and not before), and
the sleep hook: the next start pointed at the system in use before
hibernating with an update waiting, the update put back after waking, and
an update that already had its try left alone. The VM has no battery:
`TAKUMI_POWER_SUPPLY` points the commands at a folder that pretends to be
one.
