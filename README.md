# Takumi OS

**匠 Takumi** means *master craftsman*.

A desktop operating system on Arch Linux, built for a computer that software
agents work on. Takumi makes its system changes through commands that declare
their risk, a coding agent's work can be put back, and requests for passwords
and permissions come to one place on screen.

**Pre-alpha.** It runs, installs and updates in a test VM. It has not yet
booted on real hardware.

## What it does

- **The assistant has no shell.** It can only call `takumi` commands.
  Read-only ones run. Anything else is shown to you as the exact command
  before it runs, and every request and answer is kept in a transcript in
  your home folder.
- **Risk is declared per command.** Each command states its risk in its own
  header. "Always allow" is offered only for the lowest risk. Updates,
  rollbacks and disk changes ask every time, and take Shift+Enter: Enter
  alone does not approve them.
- **An agent's turn can be taken back.** Each turn a coding agent takes is
  snapshotted into a separate store. `takumi agent back` returns the folder
  to how it was before that turn, without touching your repository's history.
- **A ledger of what agents did.** `takumi agent ledger` lists the commands a
  session ran, the files it wrote, and each system change it asked for, with
  your answer.
- **Prompts say who is asking.** When an agent needs your password, the
  prompt names the agent and the command it wants to run. Administrator
  prompts, the keyring, GnuPG and SSH passphrases, screen sharing, camera and
  location are all asked in the same place, the Core.
- **One list of commands for everyone.** The launcher, the assistant and
  connected agents are built from the same manifest. The assistant can do
  nothing you could not type yourself.
- **Updates that undo themselves.** Each update boots a new Btrfs root and
  keeps the last one. If an update does not reach the login screen, the
  computer boots the previous root and says so at login. `pacman -Syu` still
  works. The order of writes to the disk and the boot firmware is
  model-checked in TLA+, with a power cut possible between any two steps.

## The desktop

One object sits over your windows: **the Core**. At rest it is a capsule of
status. It opens into the launcher and command palette (`Super+Space`), quick
settings, your day, and every question the system asks you. Windows sit on
**the Strip**, a scrolling row built on niri. **The Sky** behind them follows
the time of day, and each of the 55 themes has its own dawn, day, dusk and
night.

## What it looks like

Screenshots of the real system from this repository, running in the test VM
(`test/vm`), not mock-ups.

| | |
|---|---|
| ![The login screen](docs/screens/login.jpg) | ![Two apps on the Strip](docs/screens/desktop.jpg) |
| The login screen: the Sky at night, the time, one field, and Restart or Shut down | Two apps on the Strip; the Core names the one you are in and maps the strip |
| ![Quick settings](docs/screens/quick.jpg) | ![Today](docs/screens/today.jpg) |
| Quick settings from the status marks (`Super+I`): switches, the sound, capture | Today from the clock: the day's light, the month and what apps said earlier |
| ![The Palette](docs/screens/palette.jpg) | ![A theme shown before choosing it](docs/screens/themes.jpg) |
| The Palette rising out of the Core: the way in, and the apps you open most | Moving through themes shows each one on the shell and the Sky; Esc puts yours back |
| ![Emoji](docs/screens/emoji.jpg) | ![Clipboard history](docs/screens/clipboard.jpg) |
| Emoji by name (`Super+.`): Enter types it where you were | What you copied (`Super+P`): Enter pastes it |
| ![A screenshot in the Core](docs/screens/capture.jpg) | ![Recording](docs/screens/recording.jpg) |
| A screenshot shows in the Core, a press away from opening | Recording: a red mark with the time; press it to stop |
| ![Something is wrong](docs/screens/doctor.jpg) | ![Asking in place](docs/screens/confirm.jpg) |
| "Something is wrong": the check that fixes what is safe | Risky rows ask in place: "Press Enter again to shut down" |
| ![Get apps by name](docs/screens/shelf.jpg) | ![The lock screen](docs/screens/lock.jpg) |
| The Shelf: apps by name, installed just for you | The lock screen in the ember theme |
| ![Wi-Fi in the Core](docs/screens/wifi.jpg) | ![Share a network](docs/screens/wifi-share.jpg) |
| Wi-Fi in the Core: the network you are on, saved ones, the rest | Enter on your network: a code a phone's camera scans to join |

## Status

`0.1.0`, pre-alpha. What is real today, tested in the VM:

- the installer, the login screen, the session, the shell (Sky, Core, Lock)
  and the Palette with apps, windows, settings, power, keys, themes, the
  Shelf and the first week's start rows
- atomic rooms end to end: an update builds a new room, a room that does not
  reach its login screen sends the computer back to the last good one on its
  own and says so at login, rollback by choice, pruning
- app notifications as Core notices, do not disturb, plain-word rows that
  ask in place instead of opening a terminal
- Wi-Fi in the Core, on simulated radios: join with the password typed in
  place (a wrong one is known in seconds), hidden networks, forget, share by
  a code a phone scans, and hotel sign-in pages that open by themselves
- password requests from the system in the Core, never a terminal; sound
  (where it goes, per-app volume, a mark while the microphone is in use);
  screens (bigger or smaller, turned, arranged, each change undone by itself
  unless kept); power profiles, idle times, low-battery notices
- Takumi's own boot: the 匠 splash, no menu, a quiet kernel, and the login
  screen rising out of the splash
- Quick settings and Today in the Core, a word under the pointer for every
  mark, marks for do not disturb, staying awake, the night light and a
  recording, the keyboard layout, and screen-reader names throughout
- capture without an app: screenshots shown in the Core, screen recording
  with a stop mark, a colour picker, text and QR codes read off the screen
- clipboard history and emoji in the Palette, one-time codes copied from a
  message, what apps said earlier
- Bluetooth in the Core with pairing that shows the code (against a fake
  BlueZ), `takumi doctor`, firmware through fwupd, and updates and rollback
  as conversations in the Core instead of a terminal
- fifty-five themes with phases: Takumi's own and the community palettes
  people already use

- the setup disc and disk encryption: install from the disc, one password
  from boot to desktop, a recovery code ([iso.md](docs/iso.md),
  [encryption.md](docs/encryption.md))
- for someone new to Linux: apps that open at login, closing
  apps before shutting down, force quit, zoom, remote help, the login keyring
  opened with your password, Free up space, restore points, update failures
  said in words, OneDrive, Google Drive and Dropbox as folders, writing a disk
  image to a USB stick, settings by topic and Help in the Palette, erasing the
  computer and setting one up for someone else
- for work: tabs in a column, named workspaces and apps that always open on
  one, a hot corner for the overview, glass windows, a drawing tablet kept to
  one screen, and screen sharing that changes what the call sees as you go,
  holds your messages and hides passwords and codes while it runs

Not yet: real hardware (so no real Wi-Fi card or Bluetooth adapter yet), and
an x86_64 setup disc (the disc is built and tested for the ARM VM).
[docs/roadmap.md](docs/roadmap.md) has the order.

## Install

**From the setup disc** (a PC with UEFI, a USB stick of 8 GB or more): download
the newest setup disc from [the releases](https://github.com/realbakari/takumi-os/releases)
and follow [Installing Takumi](guide/installing.md), step by step, from the
download to the first start. The disc has not yet been started on real
hardware ([docs/iso.md](docs/iso.md) says what is proved).

**On an Arch Linux you installed yourself** (Btrfs and systemd-boot keep
updates undoable):

```bash
curl -fsSL https://www.bakarimustafa.com/takumi/install.sh | bash
```

That downloads this repo to `~/.local/share/takumi` and runs
[`install/run.sh`](install/run.sh). Every step is a file under
[`install/steps/`](install/steps/), run in order, each one re-runnable.

## Documentation

Design and internals live in [`docs/`](docs/). Start with
[docs/00-vision.md](docs/00-vision.md), then:

- [docs/where-things-live.md](docs/where-things-live.md): what is in this repo, where it lands on disk, and what a home holds
- [docs/atomic-rooms.md](docs/atomic-rooms.md): the update and rollback model
- [docs/the-strip.md](docs/the-strip.md): the scrolling desktop
- [docs/palette.md](docs/palette.md): the one command surface
- [docs/wifi.md](docs/wifi.md): Wi-Fi in the Core: joining, sharing, sign-in pages
- [docs/harmony-keys.md](docs/harmony-keys.md): the universal Command key
- [docs/phase-themes.md](docs/phase-themes.md): themes that move with the clock
- [docs/intent.md](docs/intent.md): the assistant on Claude or OpenAI, its permission model, and `takumi mcp serve` for agents
- [docs/commands.md](docs/commands.md): how `takumi` finds and documents commands
- [docs/install-process.md](docs/install-process.md): the installer, step by step
- [docs/migrations.md](docs/migrations.md): per-user migrations
- [docs/design-language.md](docs/design-language.md): what Takumi looks like, and why
- [docs/shell.md](docs/shell.md): the Core, the Sky and the Lock: sizes, colour, motion
- [docs/vm.md](docs/vm.md): boot the real desktop in QEMU on a Mac
- [docs/testing.md](docs/testing.md): lint and tests
- [docs/roadmap.md](docs/roadmap.md)

The guide, for someone arriving from a Mac or a Windows PC, is in
[`guide/`](guide/): start with [your first hour](guide/your-first-hour.md).

## Contributing

Run `./test/run` before opening a pull request. Agents working in this repo
read [AGENTS.md](AGENTS.md) first.

## Built on

Arch Linux, [niri](https://github.com/niri-wm/niri) and Quickshell.

## License

MIT. See [LICENSE](LICENSE).
