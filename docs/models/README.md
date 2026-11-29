# The rooms model

`Rooms.tla` is a model of how Takumi stages, starts, accepts and falls back
between rooms ([atomic-rooms.md](../atomic-rooms.md)), written in TLA+ and
checked with [everystate](https://github.com/mattzcarey/everystate), a TLA+
model checker. The checker tries every order of every step, with the power cut
between any two of them, and says whether a property can ever break. If one
can, it prints the steps that break it.

The model checks the design: the order in which the commands write to the
disk, the boot partition and the EFI variables. It does not check the bash.
Each step in the model is one line in a command, named in the spec's comments,
so when the checker finds a broken order, the bash it points to is easy to find.

```
everystate docs/models/Rooms.tla                        Rooms.cfg: the properties that hold
everystate -config docs/models/findings/kernel-sync.cfg docs/models/Rooms.tla
./test/run models                                       both, as test/models runs them
```

Install it with `npm i -g everystate` or `brew install mattzcarey/tap/everystate`.
Without it, `test/models` says so and passes, the way `test/qml` treats
`qmllint`. `Rooms.cfg` takes about ten seconds on eight cores (about 4 million states).

## What it models

Each of these is an action, and the power can go between any two of its steps:

| Action | The code |
|---|---|
| Start: the one-shot entry if there is one, else the default, else the newest entry | systemd-boot |
| A power cut or a reboot: memory gone, the disk and EFI variables kept | |
| Judge a staged room: desktop up, or failed and restart | `commands/room/health` |
| Accept: `status=good`, then `bootctl set-default`, then prune | `commands/room/accept` |
| Prune: what it keeps, then each room deleted in three steps | `commands/room/prune`, `rooms_delete` |
| Write an entry: copy the kernel and initramfs, remove the old entry, write the new one; a copy may fail | `rooms_write_entry` |
| Update: snapshot, `status=building`, upgrade (may fail or break the desktop), write the entry, `rooms_bootable`, `status=staged`, `bootctl set-oneshot` | `commands/update/main`, `commands/update/prepare`, `commands/room/{snapshot,upgrade,stage,discard}` |
| Go back by hand to a room that worked | `commands/room/use`, `commands/rollback/main` |
| A restore point | `commands/room/snapshot` |
| pacman in the running room, its lock held while the kernel hook runs (`KernelSync`) | `etc/pacman.d/hooks/95-takumi-room-kernel.hook`, `commands/room/kernel-sync` |
| Hibernate and wake (`Hibernate`) | `default/systemd/system-sleep/takumi-rooms` |
| Migrations at each login, before the desktop is judged, in a home every room shares; one that installs a package fails while the room's pacman lock is there | `commands/migrate/main` |

## The properties

| Property | Says | In `Rooms.cfg` |
|---|---|---|
| `KnownGoodBootable` | a room marked good or left starts a desktop, and its subvolume is there | holds |
| `InUseNeverPruned` | the running room and the default are never deleted | holds |
| `WakesWhereItSlept` | waking from hibernation resumes the room that hibernated | holds |
| `MigrationsInOrder` | a migration runs only when every one before it is done | holds |
| `MigrationsNotRepeated` | a migration that is done never runs again, after a failure or otherwise | holds |
| `DefaultBoots` | whenever the power goes, the next start without a one-shot is a room that works | breaks, below |
| `FailedTryLandsOnLastGood` | after a failed try, the next start is the last room that worked, and it comes up | breaks, below |
| `StagedWillBeTried` | a staged room that is not running is the one to try at the next start | breaks, below |

A migration cut short between finishing and writing its marker runs again.
That is the rule ([migrations.md](../migrations.md): a migration may be
interrupted and re-run), so "done" in the model means "marker written".

## What the checker found

Each finding has a `findings/*.cfg` that reproduces it. `test/models` expects
each one to still break; once the bash is fixed, the test says to move the
property into `Rooms.cfg` and to update this page.

**The default room's kernel copied over in place** (`findings/kernel-sync.cfg`,
`findings/use-rewrites-default.cfg`, `findings/use-rewrites-default-after-try.cfg`).
`rooms_write_entry` in `lib/rooms.sh` copies a kernel with
`install -m644 "$k" "$dir/linux"`, over the file the room's entry already
names, then the initramfs, then removes the entry and writes it again. When
that room is the default, a power cut during the copy leaves the default
entry pointing at a half-copied kernel, or at a new kernel with the old
initramfs. A power cut between `rm -f` and writing the entry leaves no default
entry, and systemd-boot starts the newest entry instead, which may be a failed
room. Two ways in:

- pacman in the running room: `95-takumi-room-kernel.hook` runs
  `takumi room kernel-sync`, which rewrites the running room's entry. The
  running room is usually the default. Four steps: start, pacman upgrades the
  kernel, the hook starts copying, the power goes.
- `takumi room use X` when X is already the default: run it twice before
  restarting, or "Go back" twice. The second run copies X's kernel over itself.

If a staged try then fails, the start after it falls back to that default and
does not come up (`FailedTryLandsOnLastGood`). Other rooms keep their own
kernels and still start from the boot menu.

With the entry written so that a power cut leaves either the old one or the new
one, never a mix (a copy of the spec where the two steps that change a
written entry leave it as it was), `DefaultBoots` and
`FailedTryLandsOnLastGood` hold, with `KernelSync` on too: 8.9 million states.

**A room left staged with no try coming** (`findings/staged-without-try.cfg`).
`commands/room/stage` writes `status=staged`, then runs
`bootctl set-oneshot`. A power cut between the two leaves the room staged with
no one-shot. A try that hangs before login ends the same way: systemd-boot has
already cleared the one-shot, and `takumi room health` never ran to mark the
room failed. Nothing moves a room out of `staged` except health and accept,
which run only inside that room. From then on `updates_ready` in `lib/clock.sh`
names it, so `takumi update` offers "Restart now to use it" and the restart
starts the default again. `takumi update prepare --auto` never builds, and
`takumi room prune` keeps the room. `takumi room report` says "Update did not
start" once. Nothing is lost, but no update is prepared again until the room
is discarded by hand.

## What it leaves out

- **One command at a time.** `takumi update` holds a lock, but `takumi room use`,
  `takumi room prune` and pacman do not, and the model never runs two of them
  at once.
- **Boot counting.** Staged entries carry `+3` tries and `systemd-bless-boot`
  renames them; the model relies on the one-shot alone.
- **Another login manager.** With greetd (Takumi's), a room whose login
  screen never appears is marked failed. Under another login manager, a room
  nobody logs in to is accepted without its desktop being seen; the model has
  only the greetd case.
- **Going back to a failed room by hand.** `takumi room use` marks a failed
  room good again; the model goes back only to good or left rooms, as
  `takumi rollback` does.
- **Carrying settings over, the half-built rooms a later background build
  throws away, and the 8 GiB and `bootctl` checks** before a build. A room
  half-built by `takumi update` (not on the charger) and cut short stays
  `building`, and prune keeps it.
- **Plain sleep, restore point names, pins, and what files contain.** A room
  either starts a desktop or does not.
- **Small numbers.** Three rooms and two migrations in `Rooms.cfg`. Orders
  that need a fourth room are not tried.
