# Boot

From the power button to the login screen, and from Shut Down to off.

## What you see

1. The computer's own logo, from its firmware.
2. No menu: systemd-boot starts the default room at once. Hold Space while
   the computer starts to choose another room
   ([systemd-boot's keys](https://www.freedesktop.org/software/systemd/man/latest/systemd-boot.html#Key%20bindings)).
3. The splash: a mark, one word, one line. The 匠 mark stands on the night,
   and under it a short line fades out at both ends, with a light running
   along it every three seconds while the computer works and a faint glow of
   the accent about it. There is no field: when an encrypted disk asks for
   its password, the same line lights up in the accent, "Password" stands on
   it in the computer's language, and what you type appears there as dots.
   While the disk opens it says "Checking…". After a wrong password the line
   is red until you type again, and "Wrong password. Try again" stands under it. Under it, too, are Caps
   Lock, when it is on, in amber, and the keyboard you type on when that is
   not US English. systemd's own sentence ("Please enter passphrase for disk
   takumi") is not shown. Firmware that installs while the computer restarts
   shows "Putting the update in place", and the line fills as it goes. All of
   it is drawn larger on a larger screen: one and a half times from 1000
   lines, twice from 1400.
4. The login screen arrives. The first one since the computer started opens
   on the splash's picture; the mark goes out, the sky comes up, and the line
   travels down to its place on the login screen, where it is the line you
   type your password on. The time, the date and your name follow. After a
   logout the login screen only fades in. With more than one screen each has
   the sky, and the face is on one of them, whole: the built-in one, or with
   its lid shut the largest other; moving the pointer to another screen
   brings the face there (`panes` and `pane` in `shell/greeter.qml`).
5. Shutting down and restarting show the splash with the word for it on
   the line ("Restarting", "Shutting down"), and never wait long on a
   service that will not stop. From the login screen, Restart and Shut down
   first bring the splash's picture back over it (the night, the mark, the
   line and the word, faded in and held a moment), so the splash that
   follows is the same picture; with reduced motion that is a fade too, and
   the light rests in the middle of the line. From the desktop,
   Restart, Shut down and Log out ("Logging out") do the same once your apps have closed:
   the picture fades over every screen, holds about a second, and then
   logind is asked. If logind says no, the picture lifts and the Core says
   "This computer could not restart" (or shut down), with logind's reason
   under it.

Press Esc during the splash to see the messages behind it.

## How it works

| Piece | Where |
|---|---|
| Install step | `install/steps/30-boot.sh`, safe to run again |
| The splash | `default/plymouth/takumi/`: `takumi.script` for plymouth's [script module](https://www.freedesktop.org/wiki/Software/Plymouth/Scripts/), installed to `/usr/share/plymouth/themes/takumi`. It places everything again, and picks its pictures' size again, when the screen changes size while the computer starts. Asked for the same password a second time after an answer, it knows the answer was wrong |
| Its words | the install step writes them into the installed `takumi.script` from `default/words`, in the language in `/etc/locale.conf`. The initramfs carries one font, Inter (`Font=` in `takumi.plymouth`, which Arch's plymouth hook copies), so Japanese and Chinese stay English there. A later language change reaches this screen when the boot step runs again |
| Seeing it | `test/splash` draws it with plymouth's X11 renderer in a virtual screen, in CI: the splash, the line asking, typed dots, checking, a wrong password and the German word, kept as pictures with the run. Caps Lock cannot be sent to that window |
| Its images | drawn by `install/plymouth/render.qml` the way the shell draws the emblem: the mark, the line, the line lit and the line red (`line`, `lit`, `wrong`), its light and a dot. The glow is `install/plymouth/glow.py`'s, dithered so that no rings show (also `shell/Parts/boot-glow-*.png` for the login screen's copy). Each is there at three sizes (`-1`, `-15`, `-2`) and none is ever scaled |
| Initramfs | `etc/mkinitcpio.conf.d/takumi-plymouth.conf` puts plymouth right after `systemd` (or `udev`) |
| The security chip | `etc/systemd/system/systemd-tpm2-setup-early.service.d/takumi.conf` and `etc/mkinitcpio.conf.d/takumi-tpm.conf` (below) |
| No menu | `timeout 0` in `<esp>/loader/loader.conf` |
| Quiet start | options in `/etc/kernel/cmdline`, copied into each room's boot entry, or into its signed image with Secure Boot ([security.md](security.md#secure-boot)) |
| The arrival, and leaving from the login screen | `commands/greeter/main`, `shell/Parts/Arrival.qml` (`leave()`, `stay()`) and `shell/greeter.qml` |
| Leaving from the desktop | `commands/power/off`, `restart`, `logout` through `power_go` in `lib/power.sh`, which calls `qs -c takumi ipc call core farewell <restart|off|logout>` (and `core stay <words> <reason>` after a refusal); `shell/Core/Farewell.qml` shows `Arrival.qml`'s `leave()` over each screen. Without a shell that answers, the command acts at once |
| Shutting down | `etc/systemd/system.conf.d/10-takumi.conf`, `etc/systemd/user.conf.d/10-takumi.conf`, `etc/systemd/system/user@.service.d/10-takumi.conf` |
| No graphics driver | `commands/session/start` (below) |

**When the graphics driver cannot draw.** On a real computer niri then keeps
running with no screen at all. Six seconds into the session, `takumi session
start` asks niri for its screens; with none, it ends that start and starts niri
again with Mesa's software driver (`kms_swrast`), without animations, and the
Core says once "Graphics are running without their driver". The failure is
kept in `~/.local/state/takumi/drawing-failed` with the kernel and Mesa
versions, so later logins draw on the CPU at once, and the first login after
an update that changes either tries the driver again.

**The security chip, with Secure Boot.** A room started as one signed image is
one systemd measures, so `systemd-tpm2-setup-early` prepares records in the
security chip (TPM) from the initramfs
([systemd-tpm2-setup](https://www.freedesktop.org/software/systemd/man/latest/systemd-tpm2-setup.service.html)),
and `systemd-pcrproduct` and `systemd-pcrlogin@` write to them later. The first
waits for the chip through `tpm2.target`, which Arch's initramfs does not carry,
so it could start before udev had seen the chip; all three then failed at every
start and `takumi doctor` said so. Takumi's drop-in waits for the chip, five
seconds at most, and goes on without it. The initramfs also gets udev's
`60-tpm2-id.rules`, which marks chips that cannot keep these records. Nothing
that opens the disk or checks signatures depends on them.

The kernel options, each for one reason:

| Option | Why |
|---|---|
| `quiet splash loglevel=0 udev.log_level=0 rd.udev.log_level=0 systemd.show_status=false rd.systemd.show_status=false` | the splash instead of kernel, udev and systemd messages during boot, restart and shutdown; every message still reaches the journal, and Esc during the splash shows them |
| `initramfs_async=0` | unpacks the initramfs synchronously so Linux 7.1+ does not race `/init` and `plymouthd` ([kernel-parameters](https://docs.kernel.org/admin-guide/kernel-parameters.html)) |
| `vt.global_cursor_default=0` | no blinking cursor on the text console |
| `plymouth.ignore-serial-consoles` | a serial console, when there is one, keeps its text and the screen keeps the splash |
| `vt.default_red=11 vt.default_grn=15 vt.default_blu=20` | the text console's black is the splash's night, `#0b0f14` |
| `systemd.tty.term.console=dumb` | the console is a plain terminal to systemd ([kernel-command-line(7)](https://www.freedesktop.org/software/systemd/man/latest/kernel-command-line.html)): it is sent no escape codes and asked nothing, so no step of the start waits on an answer the splash is holding |
| `zswap.enabled=0` | swap is zram, compressed memory; zswap in front of it would compress every page twice ([tuning.md](tuning.md)) |

### Between the splash and the login screen

Plymouth quits once the system is up, and greetd puts the text console
back into text mode before it starts the login screen (it does so for every
session it starts). So for a moment the console is what shows, and then cage
draws its first, empty frame. Plymouth's `quit --retain-splash` cannot keep
the picture up over that, because the console repaints the screen as soon as
plymouth lets go of it. So the moment is made short and quiet instead:

- the console's black is the splash's night, so it reads as the same dark;
- nothing is printed there: `etc/sysctl.d/90-takumi.conf` holds `kernel.printk = 0 4 0 3`, `default/systemd/system/greetd.service.d/takumi.conf` sends greetd's output to the journal and resets the VT (`TTYReset`, `TTYVHangup`, `TTYVTDisallocate`), and the login screen's messages go to the journal
  (`journalctl -t takumi-greeter`), going straight to logind instead of
  trying seatd first;
- left idle for five minutes, the login screen fades to true black (`shell/greeter.qml`) to protect OLED panels; any key or pointer movement lifts it, and the key that wakes it is not typed into the password;
- the login screen's first picture is the splash's, drawn at the size and
  place plymouth draws it, in the same three sizes, and twice as large again on a screen at least 1200 pixels
  tall and denser than 192 dpi, as plymouth does;
- the sky is painted behind that picture, not before the first frame, and the
  rise waits for it (two seconds at most);
- the login screen's compiled QML and shaders are kept in
  `/var/cache/takumi/greeter` (the greeter user's home is `/`), so a boot
  does not compile the login screen again.

In the VM, from the splash's last frame to the login screen's first: 1.35 s,
of which cage's empty frame is 0.75 s. It was 5.4 s, with two lines of text on
the console.

### Shutting down

A service that has not stopped 10 seconds after it was asked is ended, in
the system and in your own session, instead of systemd's minute and a half.
The manager of your own services gets 15 seconds, not two minutes. A unit
that sets its own `TimeoutStopSec=` keeps it.

## Changing it

- Redraw the splash's images after changing the emblem: in a Takumi session,
  `OUT=/tmp/takumi-plymouth qs -p install/plymouth/render.qml` and
  `python3 install/plymouth/glow.py /tmp/takumi-plymouth`, then copy the
  folder into `default/plymouth/takumi/`, its three glows into
  `shell/Parts/` as `boot-glow-*.png`, and run the install step again.
  `test/boot` checks that the login screen's copy of the splash still matches.
- Plymouth not installed: the step says so, and the computer starts with text.

## Not provable here

- A real graphics driver failing: `test/boot` proves the switch to drawing on
  the CPU against a fake niri with no screens, not on real hardware.
- A real computer's firmware logo and its own screen density. The VM's screen
  shows the middle of the three sizes; the largest was looked at only as the
  login screen's copy draws it.
- Kernels that hand the console over late (`CONFIG_FRAMEBUFFER_CONSOLE_DEFERRED_TAKEOVER`):
  there the console may never be drawn, and the moment is plain black.
- The password line on a real computer with an encrypted disk: it was seen
  with plymouth itself on the VM's screen, asking, typed on, checking and red,
  but not in front of a disk. Caps Lock there is unproved: `test/splash`'s
  window cannot be sent it.
- `systemd.tty.term.console=dumb` guards against a wait that needs the splash
  on the same console as systemd; the VM's console is its serial port.

## Testing

`test/boot` runs anywhere: the splash's files are all there, its colours and
geometry match what the login screen draws, and the kernel options keep the
console's night. In the VM, `test/vm shot` during a restart shows each stage.
`test/power` checks that Restart, Shut down and Log out ask the shell for
the farewell before logind, ask it to lift after a refusal, and act at once
when no shell answers.
