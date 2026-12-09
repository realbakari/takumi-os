# The setup disc

One file, `takumi-<version>-<arch>.iso`, that starts Takumi's setup on any
computer with UEFI: written as it is to a USB stick, or given to a virtual
machine as its CD. It carries every package an install needs, so installing
needs no network. What the person sees is in [setup.md](setup.md); the disk
it makes is in [encryption.md](encryption.md).

## Building it

On Arch Linux (x86_64) or Arch Linux ARM (aarch64), as root; the image is for
the architecture it is built on:

```bash
sudo pacman -S --needed arch-install-scripts squashfs-tools libisoburn mtools dosfstools jq
sudo install/iso/build.sh out/
```

It takes about 15 GB of scratch space (`TAKUMI_ISO_WORK`, default
`/var/tmp/takumi-iso`) and writes `out/takumi-<version>-<arch>.iso` with a
`.sha256` beside it. `install/iso/build.sh --packages x86_64` lists what the
disc runs and what it installs, without building. `TAKUMI_ISO_LOOK=0` builds
a smaller disc with the setup screen alone, without the desktop to look
around in.

### On GitHub

`.github/workflows/disc.yml` builds the x86_64 disc on GitHub's runner, inside
Arch Linux's own container, run privileged for pacstrap's mounts: by hand
(Actions › Setup disc › Run workflow) or by pushing a tag `v*`. Arch's
container image leaves man pages, locales and help out of what it installs
(`NoExtract` in its `/etc/pacman.conf`), and pacstrap reads the same file,
so those lines go first. The disc is kept with the run for 30 days and, when
asked or tagged, published as a prerelease. A release holds files up to
2 GiB, so a bigger disc goes up in parts of 1900 MiB beside the checksum of
the whole disc, and the release says how to join them on Windows
(`copy /b`), Mac and Linux (`cat`). The first, from `ab8b8b3`, built in
about ten minutes: 5.0 GB, every package of the lists carried.

## What is on it

```
takumi/root.sfs          the setup system, read-only (squashfs, zstd)
takumi/repo/             every package of the three lists below, and their
                         dependencies, as a pacman repository (takumi-media)
EFI boot partition       systemd-boot, the kernel, the setup system's initramfs
```

| List | Is |
|---|---|
| `install/iso/live.txt` | what the setup system runs: the kernel, niri, Quickshell, the fonts, the tools that install; with the two package lists below, for looking around |
| `install/iso/target.txt` | what the new disk gets before the Takumi installer runs: base, the kernel, firmware, microcode, the keyring |
| `install/packages/base.txt`, `install/packages/desktop.txt` | the rest of Takumi, as on any install |

A bracketed architecture after a name keeps a line to that one
(`linux-firmware [x86_64]`). A package an architecture's repositories do not
carry is left out and named in the build's output.

## How it starts

1. The firmware finds the boot partition: as the CD's El Torito image in a
   CD drive, or as a GPT partition on a USB stick. Both are the same FAT
   image ([xorrisofs(1)](https://www.gnu.org/software/xorriso/man_1_xorrisofs.html):
   `-append_partition`, `-appended_part_as_gpt`, `-e --interval:appended_partition_2`).
2. systemd-boot starts the kernel at once (`timeout 0`), with the quiet
   options of an installed Takumi ([boot.md](boot.md)) and the 匠 splash.
3. The initramfs is one for every computer (no `autodetect`). Its own hook,
   `install/iso/root/usr/lib/initcpio/install/takumi-live`, mounts the disc
   by its ISO 9660 UUID, which is the moment it was built, so a disc made on
   another day is never mistaken for this one; then `takumi/root.sfs` as the
   root, read-only. `systemd.volatile=overlay` puts memory over it
   ([systemd-volatile-root.service(8)](https://www.freedesktop.org/software/systemd/man/latest/systemd-volatile-root.service.html)).
   `systemd.gpt_auto=0` keeps systemd from looking for a root partition on
   the disc.
4. greetd starts `takumi setup start` as the `live` user, which starts niri
   with the setup screen. A computer whose GPU cannot draw (a virtual
   machine without 3D) makes niri stop at once; it starts again with Mesa's
   software driver.

The `live` user may run four things as root without a password, and nothing
else: `takumi setup install`, `takumi setup look --system`, `systemctl reboot`
and `systemctl poweroff` (`install/iso/root/etc/sudoers.d/takumi-live`). Root
has no password. Its home, `/home/live`, is a tmpfs of its own (`/etc/fstab`),
empty at every start.

## Looking around first

The setup system is also the whole Takumi desktop: `build.sh` pacstraps
`install/packages/base.txt` and `desktop.txt` into it beside `live.txt`, runs
the installer's system step (`install/steps/20-system.sh`) inside it, installs
the session (`takumi-session`, the user units, `takumi.desktop`) but not the
installer's login screen, and draws the guide. A package the repositories lack
is left out, as from the disc's own packages. So the disc carries the desktop
twice: installed, in `root.sfs`, and as packages, in `takumi/repo`.

On the first setup page, **Look around first** sits beside **Continue**:

1. The setup screen runs `takumi setup look` with its answers so far on one
   line of its input. It keeps them in the live home
   (`~/.local/state/takumi/setup/answers.json`); then, through sudo,
   `takumi setup look --system` gives the disc the chosen time zone, keyboard
   (`/etc/vconsole.conf`, which niri reads through systemd-localed) and
   language (`locale-gen`, `/etc/locale.conf`), and writes
   `/etc/sudoers.d/takumi-live-look`: the live user may use sudo without a
   password until the computer turns off, since the disc has no password to
   ask for. Then niri quits.
2. `takumi setup start` sees the mark (`$XDG_RUNTIME_DIR/takumi-setup/look`)
   and runs `takumi session start` for the live user, without the setup
   screen's own settings in its environment. Its migrations build the home,
   as for any new account ([migrations.md](migrations.md)). Before that it
   links the Palette's "Install Takumi" row into the home
   (`~/.config/takumi/palette/install-takumi`, `takumi setup rows`), keeps the
   screen from locking itself (`lock = 0` in `power.toml`: there is no
   password to unlock with), and, when the setup screen was drawn on the CPU,
   starts the desktop there at once.
3. Wi-Fi, sound, Bluetooth, themes and the Palette work as on an installed
   computer. `install/iso/root/etc/polkit-1/rules.d/50-takumi-live.rules` lets
   the live user, at the computer, use NetworkManager, logind (restart, turn
   off), the clock and the keyboard without a password; nothing that reaches a
   disk. Nothing is written to a disk: the whole system is memory, over the
   disc's read-only image.
4. **Install Takumi**, a row in the Palette (type "install") and a small mark
   in the Core at rest (`shell/Setup/InstallMark.qml`, shown only where
   `/etc/takumi/live` is), runs `takumi setup resume`: it asks once, since
   open apps close, then quits niri. Logging out does the same. The setup
   screen comes back on the page, language, keyboard and place the person
   left (`takumi setup facts` gives them as `resume`).

What makes no sense before installing says so instead of failing: on the disc
the router asks `setup_live_refuse` (`lib/setup.sh`) before it runs updates
(`takumi update`), rooms (`takumi rollback`, `takumi room use`, `stage`, …),
backups (`takumi backup setup`, `now`, `restore`, `key`, `off`), firmware,
hibernation, the lock, the password, the disk's recovery code and chip, Secure
Boot and erasing. In the Core the sentence is the conversation's last word, at
a terminal a line, from a press in the shell a notice; a timer (`--auto`) and
root's services stay quiet. Each exits 0.

Looking around is offered when the disc carries the desktop
(`/usr/bin/takumi-session`) and the computer has about 4 GB of memory (3500 MB
seen by the kernel); with less, the page says so.

## Secure Boot

A computer with Secure Boot on starts only programs signed by a key in its
firmware's `db`. Most computers come with Microsoft's keys alone, so an
unsigned disc does not start on them, and neither does one signed with any
other key. There are three ways:

1. **A key the firmware already holds.** Build with
   `TAKUMI_ISO_SIGN_KEY=<key.pem> TAKUMI_ISO_SIGN_CERT=<cert.pem>`: `build.sh`
   signs systemd-boot (`systemd-sbsign`), and makes the setup system one
   unified kernel image, its kernel, initramfs and options inside it, signed
   with the same key (`ukify --signtool=systemd-sbsign`), which the disc's
   entry names with `uki`. It starts wherever that certificate is in `db`: a
   computer a person or an organisation enrolled its own keys in, or a Takumi
   computer whose own keys (`/var/lib/sbctl/keys/db/db.key` and `db.pem`)
   signed it, to install it again with Secure Boot left on. Both files or
   neither, readable, and `ukify` and `systemd-sbsign` there, or the build
   stops before it begins: a disc meant to be signed is never made unsigned.
2. **Microsoft's signature**, so the disc starts on any computer as it comes:
   that needs [shim](https://github.com/rhboot/shim) signed by Microsoft's
   third-party UEFI certificate authority, carrying Takumi's certificate,
   and starting systemd-boot signed with Takumi's key. Microsoft signs shim
   only after its [review](https://github.com/rhboot/shim-review), which
   Takumi has not been through. Not done.
3. **Secure Boot off to install**, then on from Takumi: the firmware's
   settings turn it off for the install, and "Turn on Secure Boot" sets it up
   with the computer's own keys afterwards ([security.md](security.md#secure-boot)).
   This is the way for most computers today.

Without a key the disc is built as before: systemd-boot, the kernel and the
initramfs as they are, and an entry with the options.

## Installing from it

`takumi setup install` installs every package from `takumi/repo`, read
through a pacman configuration that names only the disc (`SigLevel = Never`:
the disc itself is what is trusted; each package was checked against the
keyring when the disc was built). It installs the three lists in one
pacstrap, so the Takumi installer that runs after it (`install/run.sh`,
with `TAKUMI_OFFLINE=1`) finds nothing left to fetch. With a network, the new
computer's package lists are fetched at the end, so its first update knows
what is new.

## In a virtual machine

```bash
TAKUMI_VM_DIR=~/takumi-iso-vm TAKUMI_VM_ISO=out/takumi-0.1.0-aarch64.iso TAKUMI_VM_DISK=40G test/vm iso
```

boots the disc with an empty 40 GB disk, in a window ([vm.md](vm.md)).
`TAKUMI_ISO_DEBUG=1` at build time adds a root shell on the serial console
while it runs; never for a disc anyone else uses.

## Not proven here

- An x86_64 disc: this tree was built and installed on aarch64 (Arch Linux
  ARM in QEMU). The x86_64 lists and boot file names are checked by
  `test/iso`, not by a build.
- A real USB stick on real firmware.
- A signed disc: the signing steps are checked by `test/iso` and the same
  tools signed and verified in the VM (`systemd-sbsign` and `ukify` with a
  key made by sbctl; `sbverify` accepts both), but no signed disc has been
  built or started, and none on firmware that enforces Secure Boot. A disc
  that starts with Microsoft's keys alone needs a signed shim (above).
- Starting a built x86_64 disc on a real computer: the disc builds on GitHub
  (above), none has been started yet.
- Looking around, on a built disc. Not yet booted: that the desktop
  packages and the installer's system step go into the live root without a
  conflict; the disc's size with the desktop in it twice, and whether a 4 GB
  stick still holds it; that the tmpfs home mounts before greetd; that niri
  takes the chosen keyboard from systemd-localed in the session; that
  NetworkManager joins a network for the live user under the polkit rule;
  that niri-session starts and ends cleanly inside the setup's greetd session
  and the setup screen comes back after it; the memory the desktop leaves free
  on a 4 GB computer. `test/vm iso` with a disc built on aarch64 is the way to
  prove each ([vm.md](vm.md)).

## Testing

`test/iso` checks, without building: what each architecture runs and
carries, the live hook's mounts, the live system's own files, the kernel
options, the boot partition's place on the disc, and what looking around
needs from the build (the desktop's packages, the system step, the session,
the tmpfs home, the polkit rule). `test/setup` runs `takumi setup look`,
`rows`, `resume` and `start` against fake tools, and the router's answers on
the disc.
