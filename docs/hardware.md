# This computer

What is in this computer, whether each part works, and what Takumi set up for
it. Takumi's hardware support is data: one small file per fix in
`default/hardware/`, matched against the computer, set up inside the room an
update builds, and shown to you in plain words. A fix that turns out wrong is
undone by going back a room, and a new fix reaches every computer that needs
it with the next update.

## What you see

Type "computer", "hardware" or "drivers", or a part: "graphics", "nvidia",
"camera", "fingerprint", "touchpad", "wifi card". The Palette lists the parts:

```
This computer: Lenovo ThinkPad X1 Carbon Gen 11 · 13th Gen Intel Core i7-1365U · 32 GB memory · 9 fixes in use
Graphics: Intel Iris Xe Graphics · works, with video decoding
Graphics: NVIDIA GeForce RTX 4070 Max-Q / Mobile · NVIDIA's own driver · rests when no app uses it
Wi-Fi: Intel Wi-Fi 6E AX211 · works
Bluetooth: Intel AX211 Bluetooth · works
Camera: Intel IPU6 · works on some models
Sound: Realtek ALC287 · works
Fingerprint reader: Goodix · works
Touchpad: Synaptics · on its precise connection
Processor: 13th Gen Intel Core i7-1365U · kept cool by thermald
```

Enter on a part opens a card that says it in sentences: what the fix does,
what does not work ("Apps that open the camera directly see no camera. A USB
camera works everywhere."), and what is only in the AUR, which Takumi never
installs by itself.

A part says one of:

| It says | Means |
|---|---|
| works, or what its fix does | the part has its driver, and Takumi's fix for it is in this system |
| NVIDIA's own driver, open nouveau driver | which driver the graphics run on |
| set up at the next update | Takumi has a fix for it that this system lacks |
| set up; in use after a restart | the fix is in this system; the part still runs on the old driver until the computer restarts |
| works on some models, not supported yet | the plain truth for parts Linux does not fully drive (cameras, a Mac's T2) |
| works with its firmware | the part needs only its firmware package, and it is in this system |
| a known problem with no fix here yet, works in part; no fix here yet | Takumi knows of the problem and sets nothing up for it |
| its fix is no longer needed with this kernel (or firmware) | the fix's version bounds no longer hold, so it is not set up |
| no driver | no driver is in use, and Takumi knows no fix for it yet |

Which of these a fix can say follows from its file's `status` (below): a
`note` never says "works" for a part it does not fix, and a `firmware` file
never claims more than its firmware.

When anything waits, one more row sits nearest the field: "Set up what this
computer needs · NVIDIA graphics, Laptop sound · Enter updates Takumi, in a new
system". Enter asks first, then runs `takumi update` as a conversation.

"wifi" alone lists networks, not the chip; the computer's version, disk and
kernel are in "About this computer" (`takumi about`).

## How a fix gets set up

`takumi hardware apply` sets up the fixes that match this computer inside a
system root, and records what it did:

| When | Root | Packages from |
|---|---|---|
| The setup disc installs (`commands/setup/install`, after the disc's packages are reachable in the new system, before the Takumi installer) | the new disk | the disc; a fix whose package the disc lacks waits for the first update |
| Every update (`commands/room/upgrade`, last) | the room being built | the room's repositories, just synced |
| By hand: `sudo takumi hardware apply` | the system in use, changed as pacman changes it | its repositories |

Neither hook stops what it is part of: a fix that fails is said in the log, and
`takumi doctor` names it. First, a fix whose `kernel_below`,
`kernel_at_least` or `firmware_below` no longer holds for the root is left
out, said in the log, and what it set up before is taken back like any fix
that no longer applies. The root's own versions count: its kernels are the
folders of `<root>/usr/lib/modules` that hold a `vmlinuz` or `pkgbase`, and
its linux-firmware is what pacman's database in `<root>/var/lib/pacman`
says. Then, in order, for each root:

1. **Packages.** A fix is set up whole or not at all: if one of its packages is
   not in the root's repositories, none of it is set up, and it says which.
   Only its 32-bit libraries (`lib32-…`) may be left out, when the root's own
   `pacman.conf` has no `[multilib]`, so an update never meets a package no
   repository carries. One `pacman -S --needed` installs the rest, through
   `arch-chroot` for any root but `/`. AUR packages are only named.
2. **Files Takumi owns**, written whole from the fixes in use, each fix named in
   a comment, removed when no fix needs them:
   `/etc/modprobe.d/takumi-hardware.conf`,
   `/etc/udev/rules.d/90-takumi-hardware.rules`, and
   `/etc/mkinitcpio.conf.d/takumi-hardware.conf` for drivers needed early (at
   the disk's password, for the splash), each marked `?` so a kernel without
   one still builds ([mkinitcpio.conf(5)](https://man.archlinux.org/man/mkinitcpio.conf.5)).
3. **Kernel options** in the root's `/etc/kernel/cmdline`, which each room's
   boot entry reads ([atomic-rooms.md](atomic-rooms.md)). Options a fix added
   before and no fix wants now are taken out; options anyone else put there
   are never touched.
4. **Services** turned on for the fixes in use, and off again when the fix
   that turned one on no longer applies.
5. **The initramfs**, made again when its options or early drivers changed,
   and whenever there are early drivers: an update may have brought new
   versions of them. On the system in use, `takumi room kernel-sync` then
   gives its boot entry the change.
6. **The record**, `/var/lib/takumi/hardware.json`.

Never inside a chroot: nothing in `commands/hardware/` or `lib/hardware.sh`
reloads udev or systemd there, since both belong to the computer outside. A
room being built and the setup disc's target get their rules and services at
their first start. On the system in use, after Takumi's udev rules changed,
`hw_udev_reload` runs `udevadm control --reload` and replays the add events
of the subsystems the rules name. `hw_in_chroot` decides: it compares
`stat -c %d:%i /` with `stat -c %d:%i /proc/1/root/.` (a refusal, as when
not root, counts as no chroot), and `TAKUMI_IN_CHROOT=1`, which the setup
disc sets for its installer, says yes too. `takumi hardware dock --watch`
does nothing in a chroot.

A room being built is a copy of the one in use, so it starts from that room's
record: what an older fix added is still known, and is taken back when the fix
no longer applies.

## The fixes

`default/hardware/<name>.toml`, installed to
`/usr/share/takumi/default/hardware/`. The setup disc reads its own copy of
the tree. One fix per file:

```toml
# What it is and why, and the vendor's documentation it follows.
title = "NVIDIA graphics"            # how rows, the record and the doctor name it
part = "graphics"                    # the row it belongs to
status = "fixed"                     # fixed, firmware or note
says = "NVIDIA's own driver"         # what the row says once it is in place
driver = "nvidia"                    # the driver the device should then use

[match]
pci = ["10de:1e??", "10de:1f??", "10de:2???", "10de:3???"]
pci_class = ["03??"]
arch = ["x86_64"]

[apply]
packages = ["nvidia-open", "nvidia-utils", "lib32-nvidia-utils", "libva-nvidia-driver"]
cmdline = ["nvidia_drm.modeset=1", "nvidia_drm.fbdev=1"]
modprobe = ["options nvidia NVreg_PreserveVideoMemoryAllocations=1 NVreg_TemporaryFilePath=/var/tmp"]
initramfs_modules = ["nvidia", "nvidia_modeset", "nvidia_uvm", "nvidia_drm"]
services = ["nvidia-suspend.service", "nvidia-hibernate.service", "nvidia-resume.service"]
note = "NVIDIA's own driver, the one NVIDIA recommends for this card. …"
```

Every key of `[match]` must hold; within a key, any one value is enough. A
file with an empty `[match]` never matches, and a key Takumi does not know
makes it match nothing.

| Key | Holds when |
|---|---|
| `pci` | a PCI device's `vendor:device` (or `vendor:device:subvendor:subdevice`) matches a glob: `*`, `?`, `[0-6]` |
| `pci_class` | that same device's class matches (`03??` is any display, `0280` Wi-Fi); alone, any device of the class |
| `usb` | a USB device's `vendor:product` matches |
| `dmi_vendor`, `dmi_product`, `dmi_family`, `dmi_version`, `dmi_board`, `dmi_chassis`… | a regular expression, any case, finds the field in `/sys/class/dmi/id` |
| `cpu_vendor`, `cpu_family`, `cpu_model` | `/proc/cpuinfo` says so (numbers in decimal) |
| `dt_compatible` | an entry of `/proc/device-tree/compatible` matches a glob |
| `kernel_log` | a regular expression finds a line in this start's kernel messages |
| `arch`, `laptop`, `virtual` | the machine (`uname -m`), a portable chassis type, a hypervisor |
| `kernel_below` | the kernel is older than this version: `kernel_below = "6.14"` |
| `kernel_at_least` | the kernel is this version or newer: `kernel_at_least = "6.12"` |
| `firmware_below` | linux-firmware, as pacman reports it, is older: `firmware_below = "20250701"` |

The three version keys compare leading numbers (`6.14.2-arch1-1` is 6.14.2,
`20250613.12fe085f-1` is 20250613). The kernel is `uname -r` for This
computer and the doctor, and the root's own kernels for `apply` (any one of
them is enough). A version that cannot be read holds. They never make a
file match alone: a device or model key must hold too. When the device is
there but a version key does not hold, the fix is retired: never set up,
and its row says "its fix is no longer needed with this kernel" (or "with
this firmware", or "its fix needs a newer kernel"); its card says which
version. A fix for a bug the kernel fixes in 6.14 carries
`kernel_below = "6.14"`, and leaves by itself on the first update to 6.14.

Top-level keys: `title`, `part` (graphics, wifi, wired, bluetooth, camera,
sound, fingerprint, touchpad, processor, computer), `status`, `works` (yes,
partly or no), `says`, `driver`, and `keep = true` for a fix whose evidence goes away once
it works (a kernel message): once set up in a room it stays while its file
exists. `[apply]` holds `packages` (Arch's own repositories, multilib
included), `aur` (named, never installed), `cmdline`, `modprobe`,
`initramfs_modules`, `udev`, `services` and `note`, one plain sentence or
three for the card.

`status` says honestly what a file does, and every file names it:

| Status | The file | Its row, with no `says` |
|---|---|---|
| `fixed` | Takumi applies a change: packages beyond firmware, kernel options, module options, udev rules, services | what the driver shows, "works" |
| `firmware` | only installs the part's firmware package; the kernel's own driver does the rest | "works with its firmware" |
| `note` | sets nothing up; it describes what is known (`[apply]` holds only `note` and `aur`) | "a known problem with no fix here yet" (`works = "no"`), "works in part; no fix here yet" (`partly`) |

A fix that changes a setting cites its public source in a comment: the
kernel's documentation or bug tracker, freedesktop, the vendor, or the Arch
Wiki, and says whether it has been tried on that hardware.

The first fixes:

| File | For | Sets up |
|---|---|---|
| `nvidia-open` | NVIDIA Turing (GTX 16, RTX 20) and newer | nvidia-open, video decoding, the screen kept across sleep, early KMS |
| `nvidia-laptop`, `nvidia-turing-laptop` | the same chips in a laptop | the chip powers down when unused, NVIDIA's own udev rules; prime-run |
| `nvidia-580` | Maxwell, Pascal, Volta | nouveau's Vulkan; names NVIDIA's 580 driver in the AUR |
| `nvidia-older` | Kepler and older | a note: nouveau only |
| `intel-graphics`, `intel-graphics-older` | Intel graphics | Vulkan, Intel's video decoder; the older decoder before Broadwell |
| `amd-graphics` | AMD Radeon | Vulkan (video decoding is in Mesa already) |
| `intel-thermald`, `intel-lpmd` | Intel laptops; Meteor, Lunar and Panther Lake | thermald; the low power daemon |
| `intel-ipu3-camera`, `intel-ipu6-camera`, `intel-ipu7-camera` | Intel MIPI cameras | libcamera and its PipeWire plugin, and what does not work |
| `laptop-sound` | Intel laptop audio | Sound Open Firmware and ALSA's profiles |
| `fingerprint` | fingerprint readers on USB | fprintd; whether it drives this one, fprintd says |
| `synaptics-intertouch` | touchpads the kernel says can use SMBus | `psmouse synaptics_intertouch=1` (kept) |
| `broadcom-wl` | Broadcom chips only Broadcom's driver runs well | broadcom-wl-dkms and the kernel's headers |
| `marvell-wifi` | Marvell Wi-Fi, as in Surfaces | linux-firmware-marvell, which the default firmware set leaves out |
| `realtek-rtw88-wifi` | RTL8821CE, 8822CE, 8822BE, 8723DE | their deepest power saving off, so they stay connected |
| `realtek-usb-wifi` | Realtek USB adapters that start as a driver disc | usb_modeswitch |
| `wifi-regulatory` | any Wi-Fi | wireless-regdb: the channels allowed where you are |
| `broadcom-bluetooth` | Broadcom Bluetooth | a note; Broadcom's patch firmware is in the AUR |
| `apple-t2`, `apple-facetime-hd`, `apple-silicon` | Macs | notes: what does not work, and why |
| `apple-spi-keyboard`, `surface-keyboard` | 2015 to 2017 MacBooks; Surface Pro 7 and later | the keyboard's drivers early, for the disk's password |
| `apple-nvme-sleep` | Apple's own SSD, 2015 to 2017 | kept out of the sleep state it does not come back from |
| `framework-13-11th-gen`, `framework-13-12th-gen` | Framework Laptop 13 | Framework's own kernel options for those models |
| `framework-13-amd` | Framework Laptop 13 with AMD Ryzen | framework-system (`framework_tool`: charge limit, fans, expansion cards); the headset microphone's detection is the kernel's own quirk |
| `framework-16` | Framework Laptop 16 | framework-system; its keyboard, numpad and macropad modules (`32ac:0012`, `0013`, `0014`, `0018`, `0019`) and LED matrix (`32ac:0020`) yours at the computer (`uaccess`), so keyboard.frame.work sets their lights in a Chromium browser |
| `asus-rog` | ASUS ROG and TUF laptops | asusctl from Arch's extra repository: keyboard lights, fan curves, the charge limit; asusd starts by its own udev rule |
| `dell-xps-sound` | Dell XPS laptops | linux-firmware-cirrus and linux-firmware-ti: the speaker amplifiers' firmware |
| `lenovo-yoga-sound` | Lenovo Yoga laptops (not ThinkPad Yogas) | the same firmware, for the speakers and the bass speakers |
| `surface-pro-11` | Surface Pro 11 (Snapdragon X, by its device tree) | a note: no touchscreen, pen or cameras yet |
| `intel-panther-lake` | Intel Panther Lake graphics (`INTEL_PTL_IDS`) | linux-firmware-intel for the xe driver; the row says when xe takes over after a restart |
| `xbox-controller` | Xbox One, One S, Elite and Series controllers by cable | a note: they pair over Bluetooth too ([gaming.md](gaming.md)) |
| `xbox-wireless-adapter` | Microsoft's Xbox Wireless Adapter | a note: its driver, xone, is only in the AUR |
| `intel-wifi7-be200` | Intel Wi-Fi 7 BE200 | firmware: linux-firmware-intel |
| `mediatek-mt7925-wifi7` | MediaTek MT7925 Wi-Fi and Bluetooth | firmware: linux-firmware-mediatek; says that Bluetooth can stop answering after a restart, with no fix here |
| `qualcomm-ath12k-wifi7` | Qualcomm FastConnect 7800 (WCN7850) | firmware: linux-firmware-atheros |
| `nvidia-gb10` | NVIDIA GB10 ARM computers | NVIDIA's open modules, when the repositories carry them for ARM |
| `qualcomm-snapdragon-x` | Snapdragon X laptops, by their device trees | a note: how much works differs by model |

Problems looked into for a fix and left as notes, because no specific,
public kernel option, kernel parameter, udev or NetworkManager setting was
found for them:

- **Intel AX2xx and BE2xx Wi-Fi dropping the connection.** Turning off
  power saving (`iwlwifi power_save`, `iwlmvm power_scheme`) is a common
  suggestion in forums, not a documented fix for these chips, and costs
  battery on every Intel card; nothing is set.
- **MediaTek MT7925 Bluetooth that stops answering after a restart.**
  Reported by users; unloading btusb and btmtk at shutdown is a service, not
  a setting, and no upstream fix names it. `mediatek-mt7925-wifi7` says what
  is known: turning the computer fully off brings it back.
- **The Wi-Fi country following the time zone.** A static file cannot follow
  the time zone; the country comes from what access points announce.
  `wifi-regulatory` says so.
- **The internal microphone's boost on ASUS laptops with Realtek ALC285.**
  No quirk or option for it was found upstream, and a match key for the
  sound chip does not exist, so there is no file.

What these do not fix, said plainly:

- **Speakers.** The amplifiers' firmware is all a data file can give. When
  Linux does not know a laptop's amplifiers yet (its ACPI tables lack what
  the cs35l41 or tas2781 driver reads), the speakers stay silent and
  headphones work, until a kernel with that model's quirk; the doctor names
  amplifier firmware the kernel asked for and did not find, as "The speakers
  are missing firmware".
- **The Dell XPS's haptic touchpad** (XPS 13 Plus, 14, 16) works as a
  touchpad; its click strength has no setting in Linux.
- **The Framework 13's built-in microphone** with AMD has no setting to fix;
  a headset's microphone is found by the kernel's own quirk (since 6.7).
- **Surface Pro 11** runs on Arch Linux ARM with a device tree that is still
  on its way into Linux.

ThinkPads are covered through their parts (IPU6 cameras, audio processors,
Synaptics and Goodix readers, Synaptics touchpads, NVIDIA in a laptop).

## Thunderbolt and USB4 docks

A Thunderbolt or USB4 device reaches the computer's memory directly, so on
a computer whose firmware asks for it, a new one waits until someone allows
it. [bolt](https://gitlab.freedesktop.org/bolt/bolt) (`boltd`) keeps the
list of allowed devices. On most laptops from the last few years the
firmware's IOMMU protection lets boltd allow a device by itself, and nothing
waits.

When one does wait, the Core says "CalDigit TS4 waits for your permission"
and opens on the row **Allow this dock**. Enter asks "Allow CalDigit TS4? A
dock reaches deep into the computer: allow only one you know", and a yes
asks for your password in the Core (polkit) and enrolls the device with
boltd's `auto` policy: it is allowed now and whenever it is plugged in
again, on every room. Typing "dock" or "thunderbolt" finds the row any time;
with nothing waiting it says so.

| Piece | Does |
|---|---|
| `takumi hardware dock` | the conversation: each waiting device by name, `boltctl enroll --policy auto` (or `boltctl authorize` for one boltd knows already) |
| `takumi hardware dock --waiting` | the waiting devices: uid and name, one per line; exit 1 when none |
| `takumi hardware dock --watch` | run by `takumi-docks.service`, which starts only where `/sys/bus/thunderbolt/devices` exists: follows udev's Thunderbolt events and says each waiting device once per login |
| `etc/polkit-1/rules.d/50-takumi-bolt.rules` | allowing a device (`org.freedesktop.bolt.enroll`, `.authorize`) asks an administrator at the computer for the password, kept five minutes; read before bolt's own rules, which would let any of an administrator's programs do it silently |

Devices are read from boltd over D-Bus with `busctl`
(`org.freedesktop.bolt1.Manager.ListDevices`, then each device's `Uid`,
`Name`, `Vendor`, `Type`, `Status`, `Stored`): a peripheral whose status is
`connected` is plugged in and not allowed. Exit codes of `takumi hardware
dock`: 0 done or nothing waits, 1 bolt is missing, 2 usage, 3 you said no or
the approval was refused.

## The record

`/var/lib/takumi/hardware.json` sits beside the rooms, shared by all of them
([atomic-rooms.md](atomic-rooms.md)), and keeps one entry per room, the newest
twelve: when, each fix with its status, packages and what was left out and
why, the kernel options and services it added, and the initramfs. A
computer without rooms keeps one entry, `system`.

| Status | Means |
|---|---|
| `applied` | set up in that room |
| `waiting` | its packages were not on the setup disc; the next update sets it up |
| `failed` | pacman failed; the next update tries again |
| `unavailable` | the root's repositories do not carry its packages |

## The doctor's hardware check

`hw_doctor` in `lib/hardware.sh` is the hardware check for `takumi doctor`
([doctor.md](doctor.md)). It says, one line each:

- fixes this computer needs that this room lacks: "Takumi has fixes for this
  computer that are not in this system yet (NVIDIA graphics): "update" sets
  them up, in a new system";
- firmware the kernel asked for and did not find, read from this start's
  kernel messages ("Direct firmware load for … failed", "firmware: failed to
  load …", Bluetooth's "Patch file not found"): "The Wi-Fi is missing firmware
  (mrvl/pcie8897_uapsta.bin, in linux-firmware-marvell): "update" adds it". A
  newer firmware a driver tried before an older one it then loaded, and a
  board's own variant beside a general one, are not missing. Firmware only in
  the AUR is named as such;
- each fix's status in words, as an `ok` line: "FaceTime HD camera: a known
  problem with no fix here yet", "Marvell Wi-Fi: works with its firmware"
  (once set up), and for a fix whose `kernel_below` no longer holds, "<its
  title>: no longer needed with this kernel";
- else one line: Takumi's fixes are in place and no firmware is missing.

## A day on the laptop

`takumi hardware` says what is in the computer and which driver drives it.
`takumi hardware trial` says how those parts behaved since it started, for the
first days on a new laptop. One line a part, `ok`, `problem` or `none`:

- **sleep**: the ways the firmware can sleep (`/sys/power/mem_sleep`), and
  every sleep in the kernel's messages this start and the one before, with
  how many woke and any device that refused. Close the lid, open it, and run
  it again to see whether that sleep woke;
- **firmware**: files the kernel asked for this start and did not find
  (`takumi doctor` names the package that has them);
- **kernel**: how many error lines this start, and the two most common. Lines
  known to mean nothing (`hw_kernel_errors` in `lib/hardware.sh` names each and
  why) are counted apart and are never a `problem`;
- **graphics**, **wifi**, **bluetooth**: the driver each answers with, and a
  radio switched off by a key or by airplane mode;
- **sound**: a sound card, and an output that is not PipeWire's "nowhere";
- **brightness**, **battery**, **lid**, **touchpad**, **camera**: each seen
  or not. The battery line says its charge, how much it holds of new and
  whether a charge limit can be set.

A part a laptop should have and this one does not show is a `problem`; on a
desktop it is `none`. After the lines comes a list of eight things to try in
an ordinary day (the lid, the keys, headphones, the charger, a second screen,
Bluetooth, a video call). The lines are saved in
`~/.local/state/takumi/trial.txt`, and `takumi debug` runs it again for its
report, beside `takumi hardware` and the kernel's sleep lines, so `takumi debug share`
sends someone helping all of it.

## Commands

```
takumi hardware [--json | --card <row>]                   the parts, as lines, as the Palette's rows, or one row's card
takumi hardware trial [--quiet]                           how each part behaved since the start, saved for the debug report
takumi hardware detect [--all] [--data <dir>]             hidden: the matching fixes and what they set up, and the retired ones, as JSON
sudo takumi hardware apply [--root <dir>] [--data <dir>]  hidden: set them up in a root, and record it
```

`takumi hardware` exits 3 for a card of a part that is gone. `detect` exits 1
without data and 2 on a wrong word. `apply` exits 0 when done (a fix that
waits is not a failure), 1 when a step failed, without data or not as root,
and 2 on a wrong word.

Everything `lib/hardware.sh` reads can be pointed elsewhere: `TAKUMI_HW_LSPCI`
and `TAKUMI_HW_LSUSB` (files of `lspci -vmm -nn -k` and `lsusb` output),
`TAKUMI_HW_SYS` (sysfs; also PCI and USB when `lspci` or `lsusb` is missing),
`TAKUMI_HW_CPUINFO`, `TAKUMI_HW_MEMINFO`, `TAKUMI_HW_DT`, `TAKUMI_HW_ASOUND`,
`TAKUMI_HW_KERNEL_LOG`, `TAKUMI_HW_ARCH`, `TAKUMI_HW_FIRMWARE`,
`TAKUMI_HW_DATA`, `TAKUMI_HW_RECORD`, `TAKUMI_HW_ROOM`, `TAKUMI_HW_KERNEL`
(the running kernel's version), `TAKUMI_HW_FIRMWARE_VERSION` (linux-firmware's)
and `TAKUMI_HW_CHROOT` (`yes` or `no`).

## Not done yet

- Speaker tunings per laptop: they need filter chains measured on each model;
  a fix can name one once there are some.
- Choosing the NVIDIA chip for one app from the Palette. `prime-run` works
  from a terminal or a game's launch options.
- AMD's oldest GCN cards (Radeon HD 7000 to R9 290) stay on the older radeon
  driver, without Vulkan.
- Tuxedo and Slimbook keyboard lights, most Snapdragon laptops, and Macs
  with a T2: their tools or kernels are not in Arch's repositories.
- ASUS's GPU switching daemon (supergfxctl) and ROG Control Center's window
  are not set up; asus-linux's own guide says the first is not needed with
  NVIDIA's current driver.
- The Core does not say when a Thunderbolt device is refused or unplugged,
  and has no row to forget an allowed one (`boltctl forget` does).
- Modules DKMS builds (nvidia-open-dkms, broadcom-wl-dkms) are signed with
  this computer's own Secure Boot key once Secure Boot is set up, but the
  kernel does not check them against that key; it loads them because Arch's
  kernel does not insist on signed modules. A kernel made to insist cannot
  load them, and `takumi doctor` says so ([security.md](security.md#secure-boot)).
- Setting the Wi-Fi country from the time zone, a fix for Intel Wi-Fi
  dropping the connection, the MT7925's Bluetooth after a restart, and the
  ALC285 microphone on ASUS laptops (see the notes above).
- Saving a fingerprint: fprintd is set up here; enrolling is its own feature.
- Applying to the system in use reuses its package lists as they are; `takumi
  update` is the way that syncs them first.

## Testing

`test/hardware` runs on any machine against fake computers: a ThinkPad with
NVIDIA, a desktop with a GTX 1060, three Macs, a Framework, a Surface, an
Apple Silicon Mac, a virtual machine, an ASUS ROG, a Dell XPS 15, a Yoga and
a ThinkPad X1 Yoga, a Panther Lake ThinkPad, a Framework 13 with AMD and a
Framework 16, a Surface Pro 11, and a desktop with an Xbox controller and
adapter. It reads every fix and checks it
names only keys Takumi knows; checks what matches each computer and why; the
rows, cards and Palette words; `takumi hardware apply` into fake rooms with a
fake pacman, arch-chroot, systemctl and mkinitcpio (packages whole or not at
all, kernel options added once and taken back, files written and removed,
services on and off, the initramfs, the record, the setup disc's offline
packages, pacman failing, multilib); what the doctor hears (speaker amplifiers' firmware too); every
file's status and that it matches what the file does; status in words in the rows and the doctor;
`kernel_below` leaving a fix out on a newer kernel, `kernel_at_least` taking one in, `firmware_below`, and
`apply` reading a room's own kernel and linux-firmware; a kernel log of a megabyte, as a
computer left on for a day has; no udevadm call when the chroot helper says yes (a
fake `stat` and `udevadm`); and that both hooks are in place. `test/system` checks `takumi hardware dock` against a
fake boltd, boltctl and udevadm.

None of it has run on real hardware yet: not the fixes, not the firmware
files, not the version keys against a real kernel or linux-firmware. In the virtual machine
([vm.md](vm.md)) This computer shows a QEMU machine that needs no fix.
