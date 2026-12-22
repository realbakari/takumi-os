# Atomic rooms

How Takumi updates and how it undoes. The system you are using is never
changed by an update. An update prepares a new system next to it, the
**room**, and the next start tries it once. If the new room reaches your
desktop it becomes the default. If it does not, the very next start is the
system you had, and the Core tells you what happened in one sentence.

## Layout

One Btrfs filesystem (encrypted on a Takumi install, see the roadmap) with:

```
@rooms/20261108-093000      one subvolume per room, named by when it was made (UTC)
@rooms/20261101-201512      the one before it
@home                       /home, shared by every room
@var-log                    /var/log, shared, so a failed room's journal survives
@var-lib-takumi             /var/lib/takumi, shared: room state and the login screen's theme
```

`/` is whichever room was started. The boot partition (ESP) is mounted at
`/efi`, readable by root alone (`fmask=0077,dmask=0077` in `/etc/fstab`: FAT
keeps no permissions of its own, and systemd-boot's random seed is there), and
each room keeps its own kernel in its own `/boot`. Staging a room
copies that room's kernel and initramfs to `/efi/takumi/<room>/a/` (or `b/`,
below) and writes a
systemd-boot entry for it with that room's own kernel options
(`/etc/kernel/cmdline` inside the room). Going back to a room brings back
that room's kernel too.

With Secure Boot set up ([security.md](security.md#secure-boot)) a room is
one file instead: a signed unified kernel image,
`/efi/takumi/<room>/b/takumi-<room>.efi` (or `c/`), holding the room's
kernel, microcode, initramfs and kernel options, and the entry names it with
`uki` and carries no options of its own. The entry, its name, its tries and
everything below are the same either way.

Room state lives outside the rooms, in `/var/lib/takumi/state/<room>`
(`status=`, `parent=`, `pinned=`, times, and `reason=` for a failure), so a
new room never inherits it. The states are `building`, `staged`, `good`,
`failed` and `left` (you went back from it on purpose).

## What `takumi update` does

```
takumi update                 one at a time (a lock), needs 8 GiB free, and bootctl must find the ESP
  ├─ takumi room snapshot <new>     copy the running room
  ├─ takumi room upgrade <new>      keyrings first, then pacman -Syu inside the new room (chroot),
  │                                 sharing the package cache, then any package Takumi's lists
  │                                 (/usr/share/takumi/packages) name and the room lacks, then the
  │                                 packages nothing needs any more (below); the running room is
  │                                 not touched. Every pacman runs in its own scope (below)
  │                                 → keys out of date: renewed (pacman-key --populate, the keyring
  │                                   packages again) and tried once more
  │                                 → a server without a package (404): the package lists fetched
  │                                   afresh (pacman -Syyu) and tried once more
  │                                 → files no package owns in the way: moved aside and tried once
  │                                   more (below)
  │                                 → on failure the half-built room is deleted, nothing changed, and
  │                                   the Core says why in one sentence (docs/updates.md)
  ├─ takumi room stage <new>        carry over what changed since (Wi-Fi, Bluetooth pairings, passwords,
  │                                 hostname, time zone, printers), copy the room's kernel to the ESP,
  │                                 write its entry, prove the room can start (below), and make it the
  │                                 one to try at the next start, once
  │                                 → it cannot start: not chosen, the room is deleted, and the Core
  │                                   says why
  └─ takumi migrate --stage    per-user migrations run at your first login into it
```

## Updates that cannot be broken halfway

**pacman in its own scope.** An upgrade of systemd itself makes systemd
re-execute, and the unit pacman was started from (your session, or
`takumi-update-build.service`) can be taken down with it, leaving pacman
stopped halfway. So every pacman that installs or removes during an update,
inside a room or in place, runs in a transient scope of its own:
`systemd-run --scope --quiet --collect --unit=takumi-pacman-<pid>-<n>`
([systemd-run](https://www.freedesktop.org/software/systemd/man/latest/systemd-run.html)).
Where systemd is not PID 1 (`/run/systemd/system` is missing) or this is a
chroot (the setup disc's installer), pacman runs as it is. The helper is
`update_scoped`, used through `update_pacman` in `lib/update.sh`. A scope is
not part of the unit that started it, so a build that is stopped (unplugged,
turned off) stops the `takumi-pacman-*.scope` units too
(`update_stop_scopes`).

**Files in the way, moved aside once.** When pacman stops because files no
package owns are where a package wants to put its own
(`<package>: <path> exists in filesystem`), `update_pacman` moves those files
into `/var/lib/takumi/conflicts/<YYYYMMDD-HHMMSS>/`, keeping their paths
(`/usr/lib/foo.so` becomes `/var/lib/takumi/conflicts/20261109-100000/usr/lib/foo.so`),
and runs pacman once more. Afterwards each moved file that no package then
owns, and whose place is still free, goes back. `<folder>.moved` beside the
folder lists what is still aside. The Core says "Some files were in the way;
they were moved to /var/lib/takumi/conflicts/… and the update went on". A file
a package owns (`exists in filesystem (owned by …)`), or a folder, is never
moved: then nothing is, pacman is not tried again, and the Core says which
file could not be moved and why. For a room the files come from inside the
room; `/var/lib/takumi` is the shared one, so they survive the room.

**A room proved before it is chosen.** Before `bootctl set-oneshot`
(`takumi room stage`) or `bootctl set-default` (`takumi room use`, and so
`takumi rollback`), `rooms_bootable` in `lib/rooms.sh` checks that the room's
entry `takumi-<room>.conf` (or `takumi-<room>+<tries>.conf`) is in
`loader/entries` on the ESP, and that every `linux`, `initrd`, `efi` or `uki`
file it names is there, readable and not empty. If not, the room is not
chosen, the system in use stays the one that starts, and the command says why
in one sentence ("takumi: room 20261109-100000 cannot start:
/takumi/20261109-100000/a/linux, which its boot entry names, is missing or
empty."). `takumi update` then deletes the room.

**A kernel never copied over the one that starts.** Writing a room's entry
(`rooms_write_entry` in `lib/rooms.sh`, for `takumi room stage`,
`takumi room use` and the kernel hook's `takumi room kernel-sync`) never
writes over a file the room's entry names now. The kernel, initramfs and
microcode go into whichever of two slots, `/efi/takumi/<room>/a/` or `b/`,
the entry does not name; a signed image goes into `b/` or `c/`, never `a/`,
which the rooms code inside a room made before images empties first, so
choosing a room from such an older one never removes an image an entry
still names. The new entry is written as
`takumi-<room>.conf.new` (systemd-boot reads only names ending in `.conf`),
then renamed over the old one. Only then do the other slot and any entry under
another number of tries go. Each step is synced to the boot partition before
the next. A power cut at any moment leaves an entry naming a whole kernel
and its own initramfs, and a copy that fails (a full boot partition) leaves the
old entry as it was. Deleting a room removes its entry before its files.

**A try that never came is not left waiting.** At every start,
`takumi room health` first marks failed ("it did not start") any other room
still staged since before this start. systemd-boot clears the one-shot when
it reads it, so that room has had its try: it hung before it could be judged,
or the power went between `status=staged` and `bootctl set-oneshot`. Without
this, the room would stay staged: every update would offer a restart that
starts the old system, and nothing new would be built.

The order of all of this, with the power cut between any two steps, is
checked by a model ([models/README.md](models/README.md)).

**No build without working boot tooling.** Before anything is built,
`takumi update` and `takumi update prepare build` check `rooms_boot_ready`:
`bootctl` is installed and `bootctl --print-esp-path` finds the ESP (this
needs no root), and the ESP is mounted at `/efi` or `/boot`; with Secure
Boot set up, `ukify` and `sbctl` are there to make and sign the room. If not, the
update ends at once: "Updates cannot be prepared here: bootctl cannot find the
boot partition. Nothing changed."
([bootctl](https://www.freedesktop.org/software/systemd/man/latest/bootctl.html))

**Nothing reloaded in a chroot.** A room being built and the installer's
target are not the running system, so reloading udev (`udevadm control
--reload`, `udevadm trigger`) or systemd (`systemctl daemon-reload`, restarts)
from there would act on the wrong system. The rooms and update code calls
none of them. Code that may run in either place wraps such calls in
`update_live` (`lib/update.sh`), which leaves them out in a chroot:
`TAKUMI_IN_CHROOT=1`/`0` says so outright; otherwise, as root,
`systemd-detect-virt --chroot` (which needs root to read `/proc/1/root`;
as a user the answer is no).

At the next start:

1. systemd-boot tries the new room once (`bootctl set-oneshot`).
2. `takumi-room-health.service` (which runs at every start, and first marks
   failed any older room whose try is over, above) waits for the desktop: the shell (or the
   login screen) writes `/run/takumi/desktop-ready` once it has loaded. If
   nobody logs in, there is nothing to judge and the room is accepted.
3. If the desktop came up, `boot-complete.target` is reached and
   `takumi-room-accept.service` records `accepting` and calls `bootctl set-default`.
   Only a successful call lets it mark the room good and prune old rooms.
   A retry in the same room repeats the default selection. If the previous
   system boots instead, its health check reports the incomplete selection.
4. If a session started but the desktop never came up, the room is marked
   failed with a reason and the computer restarts. Because the try was a
   one-shot, the next start is the default: the last good room.
5. If the room cannot even start (kernel panic, a hang before login), the
   next power-on is the default again, for the same reason. You never need
   three failed starts to get your system back.

At the next login, `takumi room report` notices the newest room is not the
one running and says so once, in the Core: "Update undone: the desktop did
not start; you are on Sun 8 Nov 09:30, nothing was lost."

## Going back by choice

```
takumi rollback            the newest good room older than this one; asks first, then restarts
takumi room list           every room: when, state, pinned, kernel; "in use" and "next" marked
takumi room use <room>     start a chosen room from now on (also how you come forward again)
takumi room pin <room>     never delete this one
takumi room prune          delete old rooms (keeps the running one, the default, pinned ones,
                           and the newest three good ones); also runs after every good update,
                           and from "Free up space" (docs/updates.md)
takumi room snapshot       save a restore point (below)
```

Your files are in `@home` and never go back with a room.

`takumi rollback` ("Go back to the previous system") starts a restore point
saved in the running room when there is one (the newest), and otherwise the
newest good room older than it (`rooms_previous` in `lib/rooms.sh`).

Choosing a room by hand (`takumi room use`, `takumi rollback`) means that room:
an update made ready and still waiting for its first start no longer starts by
itself. It stays, with `status=left`, until it is pruned, and putting the
choice back says so ([undo.md](undo.md)).

## Restore points

"Save a restore point" in the Palette (`takumi room snapshot [name]`) copies
the running room as it is now, before you try something you may want to undo.
It asks for a name ("Before trying Docker"); Enter names it by the date. One
password, then "Restore point saved: Before trying Docker".

```
takumi room snapshot ["name"]        a person: asks for a name in the Core, then the line below as root
takumi room snapshot <room> --point ["name"]   root: @rooms/<room> copied from the running room
```

A restore point is a room like any other, with `point=yes`, `parent=` (the
room it was saved in) and `name=` in its state, and `status=good` from the
start: it is a copy of a room that runs. Its boot entry is written only when
it is chosen (`takumi room use`), so it takes nothing on the boot partition
until then. Everything that names a room names it by its name:
`takumi room list` in a column of its own, the boot menu, rollback's question
("Go back to the system from Mon 9 Nov 10:00 (Before trying Docker)?").
A name keeps at most 48 characters and loses `| & \ /` and control characters.

Pruning counts restore points among the good rooms it keeps (the newest three),
so three updates later one is gone; `takumi room pin` keeps it for good.

## Packages nothing needs any more

`pacman -Qdtq` names packages that were installed for another one since
removed. With rooms, `takumi room upgrade` removes them (`pacman -Rns`) in the
new room after the upgrade, so starting the room before it undoes that; the
running room keeps them, and its space comes back when it is pruned. Without
rooms, "Free up space" removes them in place. Either way a package Takumi's
lists name is never removed, even when pacman counts it as unneeded (one first
installed as a dependency stays a dependency). `pacman -Qdtq` with one `-t`
leaves out packages another one lists as optional.

## Changing the running room directly

`pacman -Syu` in the running room still works and does what Arch users
expect. Takumi's pacman hook says once that `takumi update` would have
prepared a room you can undo, and never aborts. A second hook,
`95-takumi-room-kernel.hook`, copies the running room's new kernel to the ESP
after any kernel or initramfs change, so the room keeps starting with its own
kernel.

## Erasing the computer

An erase (`takumi settings erase`) keeps only the running room: each room's
`/etc` holds the accounts, so an older room would bring back accounts whose
homes are gone ([setup.md](setup.md)).

## Installing

A Takumi install creates `@rooms/<first>` directly (see `install/vm/provision.sh`
for the shape). On an existing Arch with Btrfs and systemd-boot, installer step
`80-rooms.sh` converts the running root into the first room: it snapshots it,
points the room's fstab at its own subvolume, moves the boot partition from
`/boot` to `/efi` inside the room, copies the kernel into the room's `/boot`, and
makes the room the default. **The conversion path has not been tried on real
hardware yet.** Any other setup keeps updating in place, and the installer says
so at the end.

## Status

| Part | State |
|---|---|
| Per-room kernels, entries, state outside rooms | written; tested in the QEMU VM (`test/vm`) |
| One-shot tries, health, accept, report | written; tested in the VM, see `docs/vm.md` |
| Carry-over | written; not yet exercised with real Wi-Fi or Bluetooth |
| Restore points, unneeded packages removed in the new room | written; tested with fakes (`test/recovery`), not yet in the VM |
| pacman in its own scope, files moved aside once, rooms proved before they are chosen, no build without bootctl | written; tested with fakes (`test/recovery`), not yet in the VM or with a real systemd upgrade |
| Converting an existing Arch install | written; untested |
| Encryption with a recovery code | roadmap |
| The order of stage, start, accept, fall back, prune and migrate, with a power cut at any step | checked in a TLA+ model ([models/README.md](models/README.md)) |
| Kernels in slots and entries renamed into place; a staged room whose try is over marked failed | written; tested with fakes (`test/recovery`), not yet in the VM |
| Each room as one signed unified kernel image (Secure Boot) | written; tested with fakes (`test/recovery`, `test/security`); in the VM (no Secure Boot in its firmware): rooms built, signed with sbctl, started from their images to the login screen, staged, tried once and accepted, gone back to, and chosen from a room made before images |
