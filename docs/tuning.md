# Tuning

Small settings that make an ordinary laptop feel quicker, each with its reason.
They are installed by `install/steps/20-system.sh` and `30-boot.sh`.

| Setting | File | Why |
|---|---|---|
| Swap is zram, up to 16 GB of compressed memory | `etc/zram-generator.conf` | much faster than swapping to the disk, and nothing private is written to it |
| `vm.swappiness = 180`, `page-cluster = 0`, watermarks | `etc/sysctl.d/90-takumi.conf` | the kernel's own advice for a zram-only system: swap early into fast compressed memory, keep files cached |
| `zswap.enabled=0` | kernel options | zswap in front of zram would compress every page twice |
| I/O scheduler per disk | `etc/udev/rules.d/60-takumi-iosched.rules` | none for NVMe, mq-deadline for SATA SSDs and SD cards, bfq for spinning disks so the desktop stays responsive while something copies |
| File index on the charger | `etc/systemd/system/plocate-updatedb.timer.d/takumi.conf` | the index for file search is rebuilt when plugged in, not on battery |
| `fs.inotify.max_user_watches = 524288` | `etc/sysctl.d/90-takumi.conf` | editors, file sync and build tools watch many files |
| Services stop within 10 s | `etc/systemd/*.conf.d/10-takumi.conf` | shutting down never waits a minute and a half on one service ([boot.md](boot.md)) |
| Open files: 524288 for every service and app | `etc/systemd/system.conf.d/10-takumi.conf`, `etc/systemd/user.conf.d/10-takumi.conf` (`DefaultLimitNOFILE`) | games through Wine and Proton (esync), build tools and file sync open thousands of files at once; systemd's own soft limit is 1024; apps niri starts while it runs outside systemd (a VM, drawing on the CPU) keep the login's 1024 |
| The journal: at most 1 GB on the disk, 100 MB in memory | `etc/systemd/journald.conf.d/10-takumi.conf` (`SystemMaxUse`, `RuntimeMaxUse`) | systemd's own limit is a tenth of the disk, up to 4 GB, of logs nobody reads; the newest are kept ([journald.conf](https://www.freedesktop.org/software/systemd/man/latest/journald.conf.html)) |
| Huge pages only when a program asks (`madvise`) | `etc/tmpfiles.d/takumi-hugepages.conf`, written at each start | Arch's kernel gives every program 2 MB pages ("always"), which wastes memory on small programs and pauses the desktop while the kernel gathers them; databases, virtual machines and games that want them still ask ([transhuge](https://docs.kernel.org/admin-guide/mm/transhuge.html)) |
| Out-of-memory: the app goes, not the desktop | `etc/systemd/oomd.conf.d/10-takumi.conf`, `etc/systemd/user/app.slice.d/10-takumi.conf` | below |

## When the memory runs out

An app that eats the memory (a runaway browser tab, a build) would fill the
zram swap until the screen freezes, and the kernel's own killer comes late
and picks almost at random. [systemd-oomd](https://www.freedesktop.org/software/systemd/man/latest/systemd-oomd.service.html)
acts first: `20-system.sh` turns it on, and your apps' slice (`app.slice` of
your own service manager) asks it to watch them
([ManagedOOMMemoryPressure, ManagedOOMSwap](https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html)).
When the memory pressure inside that slice stays above 60% for 20 seconds,
or swap is 90% full, oomd stops the one cgroup inside it that is pressing
hardest, and the desktop stays. oomd writes what it stopped to the journal
(`journalctl -u systemd-oomd`), and the Core says it: "Spotify was closed to
free memory · The computer ran out of memory. Closing a few apps or browser
tabs helps." Several apps closed within a few seconds are one notice
("Spotify and 2 more were closed to free memory"), whether oomd or the
kernel's own killer ended them, and they get no crash notice as well
([notifications.md](notifications.md)).

What is covered depends on where an app runs:

| Started from | Runs in | Stopped alone |
|---|---|---|
| the Palette, and the app tiles | its own `run-<id>.scope` in `app.slice`, made by the Core with `systemd-run --scope` | yes |
| a key niri runs (`spawn`) | its own `app-niri-<app>-<pid>.scope`, made by niri when it runs as a service (`niri-session`); in a VM or when niri draws on the CPU it runs directly and its children stay in the login session | yes, except in those two cases |
| Files, and apps opened over D-Bus (Text Editor, Files) | their own service in `app.slice`, made by D-Bus activation | yes |
| a terminal | the terminal's scope, with the terminal | a program that runs away inside it is stopped alone (below); oomd stops the terminal and everything in it |
| the shell itself, and what it runs for you (Quickshell `Process`) | `takumi-shell.service` in `session.slice` | never by oomd |

niri runs in your login session, outside the slice, and PipeWire in
`session.slice`, and the shell too (`Slice=session.slice` in
`takumi-shell.service`), so none of them is a candidate. Takumi's other user
services are in `app.slice` (where systemd puts a user service that names no
slice); the app holding the memory is the one that presses. Swap is zram, so the swap
limit means compressed memory, not a disk.

**The desktop comes first.** `session.slice`, where the shell, PipeWire and
niri (when it runs as a service) live, never goes to swap (`MemorySwapMax=0`)
and has four times an app's share of the processor when both want it
(`CPUWeight=400`, against 100 for `app.slice`;
`etc/systemd/user/session.slice.d/10-takumi.conf`). So a desktop that sat
still while an app filled the memory answers at once, without waiting for its
pages to come back from zram, and a model answering on this computer or a
build running never makes the pointer or the Core stutter. niri started
directly (in a VM, or drawing on the CPU) runs in the login session, outside
both slices, as before.

**An eighth of the memory is kept for it** (`MemoryMin=12%`, of the memory
this computer has). Never going to swap covers what the desktop's programs
wrote, not their own code and pictures, which are files: when apps fill the
memory the kernel drops those first and reads them from the disk again at the
next press. What the desktop does not use of its share is anyone's. A share
holds only when every slice above says it too
([MemoryMin](https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html)),
so `user.slice`, `user-.slice` and `user@.service` carry the same line
(`etc/systemd/system/*/10-takumi.conf`). Measured in the test VM (3 GB, an app
holding 2.4 GB while every program on the disk is read, three runs each way):
the desktop read back 8,800 to 10,800 pages with it and 14,100 to 36,600
without; opening a search took as long either way, on a fast disk. At 20% the
VM stopped answering when an app asked for more than there was, so the share
is not larger. An app that asks for too much is still the one stopped.

**The kernel's killer comes to the desktop last.** When the memory is gone
before oomd could act, the kernel stops the program with the most points: its
memory, plus a handicap out of 1000 (`oom_score_adj`), each hundred worth a
tenth of memory and swap together. Every app and service of yours has 200. The
shell (`takumi-shell.service`) and niri (`etc/systemd/user/niri.service.d/`)
have 100, the lowest your own services may take, so on a 4 GB laptop they
count some 700 MB lighter, more than the shell uses. Without it, many small
programs that fill the memory together can cost you the shell, the largest
single one: in the test VM (3 GB, fourteen apps of 250 MB) it was the first
stopped in one run of two, and in none of three since, one of them with thirty
apps of 120 MB. The computer is still very slow while the memory is that full. A program begins with the handicap of what started it, so what the
desktop opens is given an app's: in the router (`bin/takumi`) for every command
and shortcut of Takumi's, and in `shell/Look/Apart.js` for the Palette and links
in notices, which also run in `app.slice`. The Lock takes 100 whoever started
it. A shortcut of your own that starts an app without `takumi app open` keeps
niri's 100.

A model on this computer runs in `app.slice` with your
apps (`takumi-models.service`, [intent.md](intent.md#a-model-on-this-computer)),
so when the memory runs out oomd may stop it, never the desktop.

A program that runs away inside an app, such as a build or a test runner in
a terminal, is stopped on its own, and the terminal stays open. Your apps
together may use 90% of the memory and half of the swap (`MemoryMax=90%`,
`MemorySwapMax=50%` on `app.slice`). When one program goes past that, the
kernel's own killer acts inside the slice and stops the biggest program
there. That happens before the swap is 90% full, the point where oomd would
stop a whole app. Without the swap limit, the slice would keep spilling into
zram until oomd closed the terminal with everything in it. After the kernel
stops one program, the app it ran in keeps running (`DefaultOOMPolicy=continue`
in `etc/systemd/user.conf.d/10-takumi.conf`). systemd's own default would end
that app too. The pressure rule (60% for 20 seconds) still stops a whole app,
for a slowdown that is not one program running away.

## Apps that rest

`takumi pulse lean`, on by itself with less than 6 GB of memory. When less than 40% of the memory is free, the apps
you have not been in for ten minutes (three, under 15%) are pressed small, the one left longest first, until half is
free. A pressed app keeps running. `takumi-lean.service` (`lib/pulse/lean.py`) asks the kernel, through the app's own
group, to move what the app has not touched into the compressed swap
([memory.reclaim](https://docs.kernel.org/admin-guide/cgroup-v2.html)); the kernel gives each page back when the app
reaches for it. No password: your own service manager owns the groups your apps run in.

It goes 32 MB at a time and stops when you come back to the app, when the app takes a quarter of the last step back
(it is in use: music, a download), when a quarter of the app is left, or when a fifth of the swap is. It leaves alone
the app you are in, one using more than a quarter of a core, one under 40 MB, the desktop, and anything outside
`app.slice`. The shell starts every app in a group of its own there (`shell/Look/Apart.js`).

Measured in the test VM (3 GB) with Firefox on one plain page: 557 MB became 275 MB, some 230 MB more was free, and
it stayed so. Coming back, the window was drawn within a tenth of a second and 99 MB was read back over the next two.
Pressing it cost 3 seconds of one core, once. Not measured: a laptop with a slow processor, where both take longer.

`on` does it whatever memory there is, `off` never, `status` says who rests. The choice is `lean` in
`~/.config/takumi/pulse.toml`. When it is off, or auto with memory enough, the service ends at once and nothing runs.
The shell is not made smaller by it. Fewer memory arenas, one drawing thread for every window and no JIT were
measured too, and each changed the shell's 330 MB by less than two runs differ, so none of them is set.

## Browser tabs that rest

On a small computer the browser is most of the memory. `takumi app tabs on`
("Rest browser tabs you are not using") writes `takumi-memory.json` into the
managed policies of Chromium, Chrome and Brave, whichever are here, with the
browsers' own
[`HighEfficiencyModeEnabled`](https://chromeenterprise.google/policies/#HighEfficiencyModeEnabled)
and
[`MemorySaverModeSavings`](https://chromeenterprise.google/policies/#MemorySaverModeSavings):
2, the soonest, with less than 6 GB of memory, else 1. It is your choice and
off until you make it, since a tab that rested loads again when you come back.
`off` removes the file. Firefox is left alone.
