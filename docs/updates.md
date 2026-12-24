# Keeping up to date

Takumi looks for updates by itself once a day and says when some are waiting.
Updating is still `takumi update`: a new system beside the one you use, which
is not touched until you restart ([atomic-rooms.md](atomic-rooms.md)). With
"Prepare updates on the charger" on, the new system is built in the background
too, and the update is one restart away.

## What you see

In the bar, updates have a door of their own beside the status marks, from
the moment the daily look finds some until they are used. While updates wait
it is the arrow and how many ("↓ 3"), in the same quiet ink as the other
marks; resting on it says "3 updates wait · press to see what changes". When
a new system is ready it turns to the accent with the words **Restart to
update**. Either way a press opens Updates (below). The daily look also says
it once in the Core, and the bar keeps saying it until you act.

## The Updates window

**Updates** among the apps (`takumi update open`; the bar's door and the
Palette's "See what the update changes" open it too) is one window that
follows an update from start to end (`shell/apps/updates.qml`,
`shell/apps/Updates/`). Its bar says when Takumi last looked:

- **Waiting.** The count is the large number, with a line of what is in it
  ("Takumi itself · 4 apps · the kernel · 12 libraries and tools") and one
  thing to press: **Prepare the update**. Under it, every change (below).
- **Preparing.** The steps on a rail: room on the disk, Takumi itself, a new
  system beside yours, downloading and installing, Takumi's new version, ready
  to start, your settings. The step it is on is in the accent with its own
  clock, and the whole update has one too. Every package is a tick that turns
  half ink once downloaded and full ink once installed; the one being
  installed is in the accent, and the count of installed packages is the large
  number. pacman's own last lines are under it, as they are. A question on
  the way (try again, free up space) is asked here, in amber.
- **Ready.** Restart now, and what is in the new system.
- **Did not finish.** Why, in its sentence (below, "When an update fails"),
  Try again, Free up space when that is the cause, and the log.
- **No updates waiting.** A successful check in the last day found no
  updates. **Look now** checks both packages and Takumi again. Only the
  command's final message confirms which desktop is running.
- **Not checked yet**, **Check again** or **Check failed**. A missing,
  outdated or failed check cannot confirm that nothing is waiting. **Try
  again** after a failed check only checks for updates. A failed installation
  has a separate retry action.

If the list changes while the window is reading it, the window discards
that result and asks once for the latest list. An unreadable or incomplete
list cannot confirm that the desktop is up to date.

Waiting, the line under Prepare says what happens: built beside the system
you use, where rooms are in use (`takumi room enabled`); in place and not to
be undone, where they are not.

Pressing Prepare runs `takumi update` as a conversation in the window
(`shell/apps/Shared/Conversation.qml`, which Computer Health uses too). Your
password is asked by the Core. An update started elsewhere, from the Palette
or a terminal, is watched the same way. Closing the window while its own
update runs only hides it: the update goes on, and the window ends with it.
A question still open then is answered No, so the update never waits on a
window nobody sees. Its last question, "Restart now?", is the Ready view's
Restart now and Later. A No to "Prepare it?" or "Update in place?" ends it
as cancelled, which the window takes calmly: the updates are still waiting.

## What changes

`takumi update changes` says what the waiting update changes, and
`takumi update changes --last` says what the last one brought. `--json` gives
the same for the window. It reads the list the last look kept
(`~/.local/state/takumi/updates-list.txt`, checkupdates' lines) into four
groups:

| Group | What is in it |
|---|---|
| Takumi itself | Takumi's own changes since the version installed, one sentence each (its commit subjects, `git log`), and its packages: `takumi-*`, niri, Quickshell |
| Your apps | packages that bring an app you can open: a desktop entry that shows, by the name it gives (`pacman -Ql`) |
| The system | the kernel, firmware, graphics and NVIDIA drivers, processor fixes, systemd, the C library, pacman, sound, network and Bluetooth |
| Underneath | everything else: libraries and tools, folded in the window |

Every package has its exact versions, and how far it moves when that is
news: **major** when its first number changes, **rebuilt** when it is the same
version built again. In the window, `--fetch` brings Takumi's new commits into
your copy first when they are not there yet (`git fetch`: nothing else
changes). When the new system is ready, or an update in place is done,
`takumi update` keeps what went in, with the room and the time, in
`~/.local/state/takumi/updates-last.json`. In place it reads that before
the upgrade, since Takumi's new version is the one in use afterwards, and it
looks again at the end (`takumi update check --local`), so the count clears.

## Watching an update

`takumi update` writes the step it is on to
`$XDG_RUNTIME_DIR/takumi/update.json`: the step, when the step and the update
began, its process, the room (or "in place"), and at the end how it ended
(`ready`, `done`, `failed`, `cancelled`) and why (`update_step` in
`lib/update.sh`). A failure writes its sentence there too, on the step it
happened on, and an update that ends without saying how is written down as
stopped, in words that follow how far it got: before anything was built,
nothing changed; while a new system was made, the one in use is as it was;
in place, after the upgrade began, some packages may already be in, and
running `takumi update` again finishes.

`takumi update watch` reads that file and pacman's own lines in
`~/.local/state/takumi/update.log`: "Packages (42)" for the total, each
"downloading…", and each "(12/42) upgrading firefox" (or "upgrading
firefox..." where pacman has no terminal). `--json` gives one reading, which
the window asks for again while an update runs.

At a terminal, `takumi update` and `takumi update watch` draw the same picture
(`lib/update-view.sh`), in place and once a second, in the theme's colours:

- what is being made, and the clock of the whole update at the right;
- every step on a rail: done with how long it took, the one it is on in the
  accent with its own clock, the rest faint. A step there was no need for
  gets a dot instead of a tick;
- under "Downloading and installing", one line for all the packages, half ink
  as they are downloaded and full ink as they are installed, with how many
  and what pacman does now.

`takumi update` first looks afresh and shows what changes, then asks. The
password is asked before the drawing starts. When sudo has forgotten it by a
later step, the picture steps aside for the question and comes back. Pacman's
own lines go to `update.log` only. When it ends, the picture stays as it
ended, with the reason under it when it failed or was stopped (Ctrl+C).
In a window under 18 lines only the current step is drawn. `NO_COLOR` is
respected, and where nothing can be drawn (a pipe, `TERM=dumb`) the lines are
printed as they come, as before.

Type "update" in the Palette. The rows come from `commands/palette/time`:

| When | Row | Enter |
|---|---|---|
| updates are waiting | See what the update changes · Takumi itself, your apps and the system, each with its versions | `takumi update open` |
| none are, after an update | What the last update brought | `takumi update open` |
| updates are waiting | Update Takumi · 42 waiting · Firefox and the Takumi kernel among them · yours is not touched until you restart | `takumi update` (asks first) |
| a successful check in the last day found none | No updates waiting · Looked at 09:12 · Enter to verify the desktop | `takumi update check` |
| no recent result or a failed check with no known updates | Update Takumi, and Look for updates | either |
| a new system is ready | Restart to use the update · the one you use now stays one restart away | restart (asks first) |
| preparing is possible here | Prepare updates on the charger · Off · builds the next system while plugged in | turns it on (asks first) |
| it is on | Prepare updates on the charger: on · Ready · restart to use it | turns it off |

Once a day at most, when updates are waiting, the Core says "Updates are ready:
42 · Press to update". It is a message like an app's: do not disturb holds it,
and a press opens the Palette on "update".

"Among them" names what a person knows: the Takumi kernel, Firefox, Chromium, the graphics
or NVIDIA drivers, device firmware, LibreOffice, the desktop.

## Looking for updates

`takumi-update-check.timer` (a user timer, every hour) runs
`takumi update check --auto`, which looks only when:

- a day (20 hours) has passed since it last looked,
- the computer is online (NetworkManager says connected, and the internet
  answers or it does not check), and
- the connection is not metered, as set or as NetworkManager guesses (a phone's
  hotspot): its `Metered` property is not 1 or 3.

It runs `checkupdates` from pacman-contrib, which syncs a copy of the package
lists in a temporary folder and compares it with what is installed: nothing on
the computer changes, no password is asked, and it also checks the Takumi repository for desktop changes. What it finds goes to `~/.local/state/takumi/updates.json`:

```json
{"count": 42, "checked": 1794218400, "important": ["Firefox", "the Takumi kernel"], "ready": false, "room": "20261101-201512", "source": "1e90190b709dacfc818ec550303b1988f19e11e8"}
```

`checked` is when both checks last succeeded (seconds), `ready` is true while a new system
is staged for the next start, and `room` is the system that was running when it
counted. When the running system is not that one (an update was used, or
undone), the count is stale and set back to 0 until the next look.
`takumi update check --local` works that out without the network, and after an
update made in place it counts what is left against the package lists the last
look fetched (`checkupdates --nosync`). `takumi session start` runs it at
every login, so a restart into the new system no longer shows the old count
and "restart to use it" until the hourly look.

A manual `takumi update check` keeps the build in the final result.
Only a running Core matching the installed revision with no pending
updates earns “Takumi is up to date”. A mismatch shows both revisions.
If IPC cannot confirm a build, the result says “Running desktop unverified”.
The Palette uses the cached update count without making an IPC request.

The last remote commit is stored in `source`. A local recount compares it
with the installed commit so pending desktop updates survive a login.
When a check fails, Takumi keeps the last complete list and stores the
failure in `checkError` (`mirrors`, `repository` or `tool`). The next
eligible timer tick retries even after a recent success. A local recount
cannot clear a failure. Both checks must succeed before automatic
preparation can resume.

After login, `takumi room report` asks the running Core for its revision.
Once per change, **Desktop loaded** shows the short revision when it matches
the installed system. A rollback warning takes priority. A manual check
shows the running revision when the Core answers and calls out a mismatch
after an in-place installation.

## Preparing on the charger

Background preparation only handles packages. It waits if the last check
found a desktop update or a fresh repository check cannot confirm the
installed version is current. Run `takumi update` to include desktop changes.

Off until you turn it on. `takumi update prepare on` enables
`takumi-update-prepare.timer` for you (every half hour), which runs
`takumi update prepare --auto`. It builds only when updates are waiting and
were counted against the running system, nothing is staged yet, the computer is
on the charger, online and not metered, the disk has 8 GiB free, and no update
is being prepared already (the lock `takumi update` holds). Then it starts
`takumi-update-build.service`, which runs `takumi update prepare build` as
root: the steps `takumi update` takes (`takumi room snapshot`, `upgrade`,
`stage`). The running system is never touched; a build that fails is thrown
away, and so are half-built rooms an earlier build left behind (a shutdown or
a power cut cut it short). Unplugged halfway, the build is stopped and thrown
away; the next half hour on the charger tries again. A build that fails is
said in words (below, "When an update fails"). When it is done, the
per-user migrations are staged as `takumi update` stages them, the
`~/.config/takumi/on/update-ready` hook runs, and the Core says "Update ready ·
restart to use it". What it did is kept in
`~/.local/state/takumi/update-prepare.log`.

While an update is prepared, by `takumi update` or in the background, the
computer does not go to sleep by itself: both hold a logind inhibitor lock
(`power_hold_awake` in `lib/power.sh`) that ends with them. Closing the lid
still sleeps it.

## When an update fails

It says why in one sentence, and offers the fix where there is one.
`update_why` in `lib/update.sh` reads pacman's own words (pacman runs with
`LC_ALL=C` so they are in English) in `~/.local/state/takumi/update.log`:

| pacman said | The Core says | Then |
|---|---|---|
| `unable to lock database` | Another program is installing software right now. | in place, when no pacman runs: "Unlock it and try again?" removes `/var/lib/pacman/db.lck` |
| `takumi: room … cannot start: …` (`takumi room stage`), `takumi: updates cannot be prepared here: …` | The new system could not be made ready to start: /takumi/…/linux, which its boot entry names, is missing or empty. | try again later; the room is deleted |
| `not enough free disk space`, `Partition / too full`, `No space left on device`, `Disk quota exceeded`, or the 8 GiB check | There is not enough space on the disk for the update. | "Free up space now?" runs `takumi update clean` in the same conversation |
| `is unknown trust`, `signature from … is invalid`, `invalid or corrupted package (PGP signature)`, `required key missing from keyring`, `unknown public key` | The keys that check the downloads are out of date. | "Try again?"; the keys are renewed first |
| `invalid or corrupted package`, `invalid or corrupted database` | A download arrived damaged and was thrown away. | "Try again?" |
| `takumi: could not move … aside: …` (below) | The update would overwrite /usr/bin/foo, and it could not be moved aside: a package owns it. | try again in a day or two |
| `… exists in filesystem` | The update would overwrite /usr/…, which is already on the disk. | try again in a day or two |
| `breaks dependency`, `unable to satisfy dependency`, `are in conflict` | Some packages in the update do not fit together yet (…). | try again in a day or two |
| `The requested URL returned error: 404` | A download server does not have part of the update yet. | "Try again?"; the package lists are fetched afresh (`pacman -Syyu`) |
| `failed retrieving file`, `Could not resolve host`, `failed to synchronize all databases` | The download servers did not answer. | "Try again?" |

A cause Takumi does not know keeps the old sentence: "The update could not be
prepared. Nothing changed; your system is as it was." Trying again uses the same
new room: what fails there (a download, the keys) stops before anything is
installed. Keys are renewed by `takumi room upgrade` by itself, once, before it
gives up, and by an update in place at "Try again?": first the keys on this
disk are made whole (`update_keys_renew`: `pacman-key --init`, which makes
pacman's own key only when there is none, then `--populate`), then the keyring
packages are fetched again. The first half needs no download, so it works when
the keyring package is itself what pacman refuses, or when
`/etc/pacman.d/gnupg` is missing or empty.
A room being built never keeps a pacman lock: the copy of one is removed.
A server without a package (404) is retried the same way, once, by
`takumi room upgrade` itself, with the package lists fetched afresh.

Before pacman runs, its key folder is checked. Arch's keyring package
refreshes the keys from the web once a week (`archlinux-keyring-wkd-sync.timer`),
and a laptop that was closed at that hour does it as soon as it wakes. On the
system in use that refresh is held still first, so none can start while the
folder is checked or while pacman runs: the timer is stopped, and a refresh
already running is waited for, up to two minutes and never killed. The
service is a oneshot, so "running" means its `ActiveState` is `activating`
(`update_hold_keys` in `lib/update.sh`). Then comes the check. A
refresh cut off between GnuPG's two steps can leave `/etc/pacman.d/gnupg`
with no `pubring.gpg` (only `pubring.gpg~`) or with a small new
`pubring.kbx` that hides the real keys, after which every package is
"unknown trust" on every try. So `pubring.gpg` comes back from
`pubring.gpg~`, and a `pubring.kbx` less than a tenth the size of
`pubring.gpg` is moved into `/var/lib/takumi/conflicts/<when>/`, never
deleted (`update_keys_repair`). After pacman the timer starts again when it
ran before (`update_release_keys`), also when the update is stopped halfway
(Ctrl-C at pacman's question, or the root shell sent TERM or HUP): the root
shell's traps start it once pacman has ended. A room is built in a chroot,
where the timer never fires, and nothing is held.

Files no package owns that are in pacman's way do not fail an update: they
are moved into `/var/lib/takumi/conflicts/<when>/` under their own paths,
pacman runs once more, and each one no package then owns goes back. When some
stay aside the Core says "Some files were in the way; they were moved to
/var/lib/takumi/conflicts/… and the update went on" (`update_aside`), and
preparing on the charger keeps the same sentence in `update-prepare.log`. A
file a package owns is never moved; that is the "could not be moved aside"
row above. Every pacman that installs during an update runs in a scope of its
own, so an upgrade of systemd cannot stop it halfway, and an update does not
start at all where `bootctl` cannot find the boot partition; a new system
whose kernel did not reach the boot partition is never chosen
([atomic-rooms.md](atomic-rooms.md), "Updates that cannot be broken halfway").

Preparing on the charger keeps what the build did in
`/var/lib/takumi/update-build.log`; a build that fails is said in
`update-prepare.log` in the same words, and in the Core once a day for each
cause ("Update not prepared · There is not enough space on the disk for the
update. Free up space, then update again").

## Free up space

"Free up space" in the Palette (`takumi update clean`) is a conversation in the
Core. It says what can go, asks once, asks for the password once, and ends with
how much came back: "4.2 GB freed".

- Old downloaded packages: `paccache -rk2` keeps the two newest versions of each
  package in `/var/cache/pacman/pkg`, and `paccache -ruk0` drops every version
  of a package no longer installed. paccache comes with pacman-contrib (Arch's
  `extra` repository), which Takumi's lists name; it is installed then if it is
  missing.
- Older systems: `takumi room prune --auto`, which keeps the running room, the
  default, pinned ones, anything staged or being built, and the newest three
  good ones ([atomic-rooms.md](atomic-rooms.md)). Btrfs gives their space back
  in the background, so it waits for that (`btrfs subvolume sync /`, at most five
  minutes) before counting.
- Packages nothing uses (`pacman -Qdtq`, never one Takumi's lists name): with
  rooms they leave with the next update, inside the new room, where going back
  undoes it; without rooms they are removed here (`pacman -Rns`).
- The system's logs: `journalctl --vacuum-size=200M`.
- The Trash, after asking a second time, since what is in it cannot be brought
  back: `gio trash --empty`.

The part that needs root is one call, `takumi update clean --system
[--orphans]`, through the password asked in the Core. It does not run while an
update is being prepared; `takumi update` offers it when it runs out of space
and passes its lock on. With rooms, old downloads still shared with an older
room come back only when that room is deleted, which is why the rooms go first.

## Starting from a package-only installation

The [one-time upgrade](../guide/updates-and-going-back.md#upgrade-from-a-package-only-release)
runs `takumi update --bootstrap` from a fresh checkout. Older routers lack
`room takumi` and `update fetch`. This mode places the checkout first on
PATH and names its router by absolute path for privileged room operations.
It installs the chosen checkout HEAD without fetching again. Local edits,
extra files, a staged room or a system without rooms stop preparation.
The ordinary update path still uses the installed router and fetches the
configured branch. Neither path replaces the running room.

## Takumi itself

An update brings Takumi's own code too, the same way it brings packages: into
the new system, never the one in use, so going back undoes it.

| When | What happens | Where |
|---|---|---|
| The daily look | `takumi update fetch --check` asks the repository for the version you follow (below) and compares it with `/usr/share/takumi/commit`, the commit the system in use was installed from. A newer one counts as one update, named first: "Takumi itself" | `commands/update/check` |
| After "Prepare it?" | `takumi update fetch` moves your copy, `~/.local/share/takumi`, to that version: a checkout forward, or back to the tested version when it is ahead only by commits the repository has too, and never when you have changed it yourself (local changes or a failed fetch stop the update before package installation). The setup disc leaves a copy that is not a checkout; it is replaced by one (`git clone --filter=blob:none`) and kept as `~/.local/state/takumi/source-before-<time>` | `commands/update/fetch`, `lib/source.sh` |
| After the new system is made | `takumi room takumi <room> copy` puts the copy in the room's `/usr/share/takumi/source` and its package lists in `/usr/share/takumi/packages`, so the room's upgrade installs what the new version lists | `commands/room/takumi` |
| After its packages | `takumi room takumi <room> install` runs the installer's system steps inside the room (20, 25, 27, 30, 40: commands, shell, services, the boot screen and its initramfs, the session), with `TAKUMI_ROOM_BUILD=1` so nothing touches the boot partition; staging the room puts its kernel and initramfs there. A step that fails throws the room away and says the system is as it was | `commands/room/takumi`, `install/steps/30-boot.sh` |
| The next login | your home's part: the new version's migrations | `commands/session/start` |

### Tested, or the newest

Two branches of the repository carry Takumi. `main` is where every change
goes; `stable` is the last commit of `main` that passed every test. GitHub
moves `stable` itself: the last job of `.github/workflows/test.yml` runs only
on a push to `main`, only when all the other jobs passed, and
`.github/stable.sh` moves the branch forward, never back and never to a commit
that is not on `main`.

A computer follows `stable`. `takumi update follow newest`, the switch at the
foot of the Updates window ("Only versions of Takumi that passed every test")
or its row in the Palette follows `main` instead; `takumi update follow tested`
goes back. The choice is one word in `~/.config/takumi/updates`
(`lib/source.sh`); `TAKUMI_REF` names another branch for one command.

- **The system is never taken back.** Ahead of the tested version, because it
  followed the newest or came from a fresh disc, it waits until the tests
  catch up.
- **No tested version yet** (a new repository, a fork): nothing new is offered
  and the rest of the update goes on. A first install takes `main` and says so.
- This covers Takumi's own code. The system's packages come from Arch as
  always.
- Not signed: a tested version is trusted because GitHub says so, over https.

Step 20 uses `install/libraries.sh` for fresh installs and updates. It installs
the shell libraries and keeps the Grid, Hands and Workshop Python modules in
their own directories under `/usr/share/takumi/lib`.

Every install records its commit: the system step from `TAKUMI_COMMIT` or the
checkout, the setup disc from `source/.commit`, written when the disc is
built. Without rooms, an update made in place runs the whole installer from
the new copy after the packages.

## Commands

```
takumi update check [--auto|--local]    look now; --auto as the timer does; --local without the network
takumi update prepare on|off|status     prepare updates on the charger
takumi update clean                     free up space
takumi update fetch [--check]           Takumi's own code: bring your copy to the version you follow; --check only asks
takumi update follow [tested|newest]    which versions of Takumi itself come; without a word, says which
takumi update changes [--last] [--json] [--fetch]   what the waiting update changes, or what the last one brought
takumi update watch [--json]            the update being prepared: its steps and every package, live
takumi update open                      the Updates window
```

| Exit | `update check` | `update prepare` | `update clean` |
|---|---|---|---|
| 0 | looked (or, with `--auto`, had no reason to) | done | done |
| 1 | no pacman-contrib, or no answer from the mirrors | it cannot here (no rooms, no build unit), or the build failed | declined, no password, an update being prepared, or `--system` not as root |
| 2 | usage | usage | |

## Not yet

- **The daily look starts only once the session starts its timer**
  (`takumi-update-check.timer`).
- **Merging any `.pacnew` in the Core.** `faillock.conf`, the one package file
  Takumi changes that has no folder for extras and keeps a new version beside
  it, is merged by the update itself. `takumi doctor` names the others and
  points to `pacdiff`.

## Testing

`test/selfupdate` runs `takumi update fetch` against a local repository
standing in for GitHub: the disc's copy replaced and kept, a checkout moved
forward, your own changes and a copy gone its own way left alone, no answer,
the daily look counting Takumi itself, and the order in which `takumi update`
fetches, copies, upgrades, installs and stages.

`test/updates` also runs `takumi update changes` against a fake list and a
fake `pacman -Ql` (its groups, names and how far each package moves, at a
terminal and as JSON, and a stale list), the step file `update_step` writes,
and `takumi update watch` against pacman's lines with and without a terminal,
a step file whose process is gone, and a failure.

`test/updates` runs on any machine with fake checkupdates, NetworkManager,
systemd, flock and notify-send: the count and the names a person knows, no
answer from the mirrors, once a day and never offline or metered, one message a
day at most and the Palette opened by a press, what is ready, a count gone stale
after a restart and what is left after an update made in place, every update row, and preparing: only on the charger,
not metered, with room on the disk, not twice, a failed build, stopped when
unplugged, on and off, and building refused to anyone but root.

`test/recovery` covers failures said in words (each cause from pacman's own
words, the fix offered, trying again in the same room, a lock nobody holds, a
server without a package), updates that cannot be broken halfway (pacman in
its own scope only where systemd runs the computer; files no package owns
moved aside, tried once more and put back; a file a package owns never moved;
a room with a missing kernel, an empty initramfs or no entry not chosen; no
`bootctl` that finds the boot partition means nothing is built; no udev
reload in a chroot), "Free up space" (one password, unneeded packages left to the next update with
rooms, the Trash asked about, how much came back) and restore points.

The code: `commands/update/check`, `commands/update/prepare`,
`commands/update/clean`, `lib/update.sh`, the update part of `lib/clock.sh` and
`commands/palette/time`, and
`default/systemd/user/takumi-update-{check,prepare}.{service,timer}`.
