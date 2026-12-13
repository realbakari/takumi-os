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
everystate -workers auto docs/models/Rooms.tla     every property in Rooms.cfg
./test/run rooms-model                                  the same, as test/rooms-model runs it
```

Install it with `npm i -g everystate` or `brew install mattzcarey/tap/everystate`.
Without it, `test/rooms-model` says so and passes, the way `test/qml` treats
`qmllint`. `Rooms.cfg` takes about half a minute on eight cores (about 9 million
states).

## What it models

Each of these is an action, and the power can go between any two of its steps:

| Action | The code |
|---|---|
| Start: the one-shot entry if there is one, else the default, else the newest entry | systemd-boot |
| A power cut or a reboot: memory gone, the disk and EFI variables kept | |
| At every start, mark failed any other room still staged from before it; then judge a staged room: desktop up, or failed and restart | `commands/room/health` |
| Accept: `status=accepting`, `bootctl set-default`, `status=good`, then prune | `commands/room/accept` |
| Prune: what it keeps, then each room deleted in three steps | `commands/room/prune`, `rooms_delete` |
| Write an entry: copy the kernel and initramfs into the free slot (a copy may fail), write `<entry>.new`, rename it over the old entry | `rooms_write_entry` |
| Update: snapshot, `status=building`, upgrade (may fail or break the desktop), write the entry, `rooms_bootable`, `status=staged`, `bootctl set-oneshot` | `commands/update/main`, `commands/update/prepare`, `commands/room/{snapshot,upgrade,stage,discard}` |
| Go back by hand to a room that worked | `commands/room/use`, `commands/rollback/main` |
| A restore point | `commands/room/snapshot` |
| pacman in the running room, its lock held while the kernel hook runs (`KernelSync`) | `etc/pacman.d/hooks/95-takumi-room-kernel.hook`, `commands/room/kernel-sync` |
| Hibernate and wake (`Hibernate`) | `default/systemd/system-sleep/takumi-rooms` |
| Migrations at each login, before the desktop is judged, in a home every room shares; one that installs a package fails while the room's pacman lock is there | `commands/migrate/main` |

## The properties

| Property | Says | |
|---|---|---|
| `KnownGoodBootable` | a room marked good or left starts a desktop, and its subvolume is there | holds |
| `DefaultBoots` | whenever the power goes, the next start without a one-shot is a room that works | holds |
| `InUseNeverPruned` | the running room and the default are never deleted | holds |
| `FailedTryLandsOnLastGood` | after a failed try, the next start is the last room that worked, and it comes up | holds |
| `StagedWillBeTried` | once a start has swept, a staged room that is not running is the one to try at the next start | holds |
| `WakesWhereItSlept` | waking from hibernation resumes the room that hibernated | holds |
| `MigrationsInOrder` | a migration runs only when every one before it is done | holds |
| `MigrationsNotRepeated` | a migration that is done never runs again, after a failure or otherwise | holds |

A migration cut short between finishing and writing its marker runs again.
That is the rule ([migrations.md](../migrations.md): a migration may be
interrupted and re-run), so "done" in the model means "marker written".

## What the checker found

The first version of the model found two orders that broke, and the bash was
changed for both. Taking either change back out of the model makes the checker
find its counterexample again.

**The default room's kernel copied over in place** (broke `DefaultBoots` and
`FailedTryLandsOnLastGood`). `rooms_write_entry` used to copy a kernel over the
file the room's entry named, then remove the entry and write it again. When
that room was the default, a power cut during the copy left the default naming
a half-copied kernel, or a new kernel with the old initramfs. It happened in
four steps through pacman's kernel hook (`takumi room kernel-sync` rewrites
the running room's entry), or by running `takumi room use` twice on the same
room before restarting. Now the files go into the slot the entry does not
name, and the new entry is renamed over the old one
([atomic-rooms.md](../atomic-rooms.md), "A kernel never copied over the one
that starts").

**A room left staged with no try coming** (broke `StagedWillBeTried`). A power
cut between `status=staged` and `bootctl set-oneshot` in `takumi room stage`,
or a try that hung before login, left a room staged forever: `updates_ready`
kept naming it, so no update was prepared again and prune kept it. Now
`takumi room health` marks such a room failed at the next start
([atomic-rooms.md](../atomic-rooms.md), "A try that never came is not left
waiting").

When the checker finds a counterexample that is not fixed yet, keep it as
`findings/<name>.cfg`: the same constants as `Rooms.cfg`, with `INVARIANT`
naming the one property it breaks. `test/rooms-model` checks that each one still
breaks, and fails once it stops breaking, so the property moves into
`Rooms.cfg` along with the fix.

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
