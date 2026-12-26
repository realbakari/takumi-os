# Where things live

Takumi is one repository. This page says what each folder holds, where it
ends up on a computer, and what Takumi keeps in a home. There are no
packages yet: the installer's steps copy the files ([install-process.md](install-process.md)).

## The repository

| Folder | Holds | On a computer |
|---|---|---|
| `bin/` | `takumi`, the router, and `tk`, its short name ([commands.md](commands.md)) | `/usr/bin/takumi`, `/usr/bin/tk` |
| `commands/` | every command, `commands/<group>/<name>`, and `groups.tsv` | `/usr/lib/takumi/commands/` |
| `lib/` | bash that commands and the installer read in: rooms, Wi-Fi, Bluetooth, sound, screens, power, the Core's conversations, the disk, the setup disc, updates | `/usr/share/takumi/lib/` |
| `shell/` | the Quickshell desktop: the Core, the Sky, the Lock, the login screen and the setup screens ([shell.md](shell.md)) | `/usr/share/takumi/shell/` |
| `native/` | C++ that Takumi builds itself: `terminal/`, the terminal's engine ([terminal.md](terminal.md)) | built by the installer and the `takumi-shell` package into `/usr/lib/qt6/qml/Takumi/Terminal/` |
| `themes/` | one folder per theme: `theme.toml`, `sample.png`, sometimes `skies/` ([phase-themes.md](phase-themes.md)) | `/usr/share/takumi/themes/` |
| `config/` | the settings a home starts with | `/usr/share/takumi/config/`, and copied into each home by its first migration |
| `migrations/` | the changes that set a home up and keep it current ([migrations.md](migrations.md)) | `/usr/share/takumi/migrations/` |
| `default/` | Takumi's own system files (below) | where each belongs |
| `etc/` | settings added to other programs' folders under `/etc` (below) | `/etc/` |
| `install/` | the installer: `fetch.sh`, `run.sh`, `steps/`, `packages/`, the Shelf's apps (`shelf.tsv`), the setup disc's builder (`iso/`) and the VM's provisioner (`vm/`) | the checkout in `~/.local/share/takumi`; the package lists at `/usr/share/takumi/packages/`, read by every update; the Shelf at `/usr/share/takumi/shelf.tsv` |
| `guide/` | the guide for people coming from a Mac or Windows | `/usr/share/takumi/guide/`, read by `lib/guide.py` for the Guide app, the Palette and the assistant ([palette.md](palette.md#the-guide)) |
| `docs/` | how Takumi works, for people changing it | the checkout |
| `packaging/` | split Arch `PKGBUILD` (`takumi-base`, `takumi-shell`, `takumi-themes`, `takumi-hardware`) | build input for pacman packages |
| `preview/` | a picture of the design in a browser | nowhere |
| `test/` | the checks (`./test/run`), and `test/vm`, the desktop in QEMU on a Mac | nowhere |
| `version` | the version | `/usr/share/takumi/version` |

### `default/` and `etc/`

```
default/app-colours/            /usr/share/takumi/app-colours/              templates that colour apps from the theme
default/app-icons/              /usr/share/takumi/app-icons/                the icons inside apps (home, back, search, trash): Hugeicons shapes, MIT
default/app-faces/              /usr/share/takumi/app-faces/                Takumi's own app icons, their tile, apps.tsv (docs/look.md)
default/palette/emoji.tsv       /usr/share/takumi/default/palette/          the Palette's emoji
default/words/<code>.json       /usr/share/takumi/default/words/            Takumi's own words in each language (docs/languages.md)
default/keyring/                /usr/share/takumi/keyring/                  the keyring's password and an SSH key's passphrase asked in the Core, in place of gcr-prompter (docs/approvals.md)
default/portal/                 /usr/share/takumi/portal/                   the portal backend for what the Core asks for apps: sharing the screen, the camera, your location, which app opens a file, screenshots, a colour, a picture for the sky (docs/approvals.md)
default/coding-agents/takumi/   /usr/share/takumi/coding-agents/takumi/     the skill Claude Code reads (linked into ~/.claude/skills)
default/coding-agents/takumi-kata/   /usr/share/takumi/coding-agents/takumi-kata/   the skill for Kata, its errors and examples (docs/kata.md)
default/shell/title.*          /usr/share/takumi/default/shell/            terminal titles follow the running program, and the marks the terminal reads (docs/the-strip.md)
default/keyd/default.conf       /usr/share/takumi/default/keyd/             Harmony's layer, for turning it back on
default/systemd/system/*        /usr/lib/systemd/system/                    a new room's health check and acceptance, the first start of a computer nobody owns yet, Wi-Fi following the time zone's country (takumi-wifi-country.path), the charge limit at each start (takumi-charge-limit) and back after charging to full once (takumi-charge-once)
default/systemd/user/*          /usr/lib/systemd/user/                      the shell, the phase clock, idle, apps that keep the screen awake (takumi-screensaver), battery, clipboard and copies that outlive their app (takumi-clipboard-hold), speaker tuning, the microphone light, Thunderbolt docks, cloud folders (takumi-cloud@)
default/wireplumber/            /usr/share/wireplumber/wireplumber.conf.d/  Bluetooth headsets connect and keep their settings
etc/firefox/policies/           /etc/firefox/policies/                      Firefox Wayland fractional scale, overscroll, swipe-back and VA-API decode
default/pipewire/               /usr/share/pipewire/pipewire-pulse.conf.d/, /usr/share/takumi/default/pipewire/   new devices take the sound; the two qualities
default/audio/tunings/          /usr/share/takumi/default/audio/tunings/    speaker tunings
default/udev/*.rules            /usr/lib/udev/rules.d/                      the microphone key's light, the keyboard light's colour, Wi-Fi power saving following the charger, a Wi-Fi card that appears given the time zone's country, the charge limit lifted once following the charger
default/hardware/*.toml         /usr/share/takumi/default/hardware/         this computer's fixes, as data (takumi hardware)
default/networkmanager/dispatcher.d/90-takumi-clock   /usr/lib/NetworkManager/dispatcher.d/   the clock is set again when a network comes up; the time zone follows it, when asked
(written by takumi dns)                                /etc/NetworkManager/conf.d/90-takumi-dns.conf   the DNS provider chosen for every network; none: each network's own
default/networkmanager/dispatcher.d/80-takumi-wifi-power   /usr/lib/NetworkManager/dispatcher.d/   Wi-Fi power saving off on the charger
default/systemd/system-sleep/takumi-rooms   /usr/lib/systemd/system-sleep/   hibernating wakes the system that hibernated
default/systemd/system-sleep/takumi-sleep   /usr/lib/systemd/system-sleep/   unmounts gvfsd-fuse before sleeping and turns off keyboard lights before hibernating
etc/systemd/logind.conf.d/10-takumi-power-key.conf   /etc/systemd/logind.conf.d/   the power button opens the Core instead of turning off at once
etc/polkit-1/rules.d/50-takumi-update.rules  /etc/polkit-1/rules.d/      the next room built on the charger, without a password
etc/polkit-1/rules.d/50-takumi-bolt.rules    /etc/polkit-1/rules.d/       allowing a Thunderbolt dock asks for the password
etc/systemd/oomd.conf.d/, etc/systemd/user/app.slice.d/   /etc/systemd/   systemd-oomd stops the app, not the desktop
etc/ufw/applications.d/takumi   /etc/ufw/applications.d/takumi              the apps the firewall knows by name
etc/pinentry/preexec            /etc/pinentry/preexec                       gpg-agent's passphrase questions asked in the Core (takumi approve pinentry, docs/approvals.md)
default/systemd/system/greetd.service.d/   /etc/systemd/system/greetd.service.d/
default/takumi-session          /usr/bin/takumi-session                     what niri starts at login
default/wayland-sessions/       /usr/share/wayland-sessions/takumi.desktop
default/greetd/config.toml      the login screen's greetd settings
default/pam/takumi-lock         /etc/pam.d/takumi-lock
default/pam/takumi-lock-finger  /etc/pam.d/takumi-lock-finger               the Lock's finger, beside its password
default/tmpfiles/takumi.conf    /usr/lib/tmpfiles.d/takumi.conf
default/plymouth/takumi/        /usr/share/plymouth/themes/takumi/          the boot splash

etc/<path>                      /etc/<path>                                 sudoers.d, sysctl.d, pacman.d/hooks, systemd,
                                                                            keyd, mkinitcpio.conf.d, modules-load.d, tmpfiles.d
etc/zram-generator.conf         /etc/systemd/zram-generator.conf
```

Takumi changes no file another package owns. It adds its settings where a
program reads a folder of extras (`sysctl.d`, `sudoers.d`, systemd's
`*.conf.d`, pacman's hooks, mkinitcpio's `conf.d`); where a program has no
such folder, an install step you can read sets it and says so.

## A home

```
~/.config/                      the settings from config/
  niri/config.kdl               Takumi's: includes the three below; settings reset puts it back
  niri/takumi/defaults.kdl      Takumi's: input, layout, binds
  niri/takumi/touchpad.kdl      the touchpad as its key or the Core left it
  niri/takumi/input.kdl         the pointer, touchpad and key repeat as the Core left them (takumi keys pointer)
  niri/takumi/motion.kdl        animations off, when you turned them off (takumi switch motion)
  niri/takumi/outputs.kdl       yours: the screens you kept from the Core
  niri/takumi/overrides.kdl     yours: loaded last, wins
  takumi/theme                  the theme you chose
  takumi/phase.toml             the clock the phases follow, or a phase you pinned
  takumi/display.toml           text size and night light
  takumi/power.toml             idle times and power profiles
  takumi/intent.toml            the assistant's engine and model; its keys are in the login keyring
  takumi/themes/<name>/         your themes, shaped like themes/<name>/
  takumi/app-colours/           your app-colour templates; they win over Takumi's
  takumi/app-faces/             your app icons (and tile); they win over Takumi's
  takumi/on/                    scripts run when something happens: theme-change, update-ready
  takumi/palette/               your own Palette providers, one script each
  takumi/sound.toml             the speaker tuning you chose
  takumi/tunings/               your own speaker tunings
  takumi/capture.toml           what a recording records, as you last chose
  takumi/camera.toml            the camera's brightness and warmth (takumi video look)
  takumi/voice.toml             dictation's model, and spoken replies (docs/voice.md)
  takumi/clock.toml             the clock's format and your other cities
  takumi/weather.toml           the weather's place, when it shows in Today
  takumi/backup.toml            where backups go and what they leave out
  takumi/browsers, takumi/prompt   the browsers and the prompt in the theme's colours
  chromium-flags.conf, chrome-flags.conf, brave-flags.conf   video on the graphics chip (takumi app video), dark mode
  niri/takumi/accessibility.kdl the screen reader at login and the pointer's size
  environment.d/60-takumi-pointer.conf   the pointer's size for apps
  fontconfig/conf.d/60-takumi-fonts.conf the fonts you chose, for every app
  qt6ct/qt6ct.conf, qt5ct/qt5ct.conf   Qt apps' colours, fonts and icons: Takumi's until you change a setting in qt6ct
  qt6ct/colors/takumi.conf, qt5ct/colors/takumi.conf   links to the look's Qt colours
  kdeglobals                    KDE apps' colour groups and icon theme from the look; your other groups kept
  zed/themes/takumi.json          Zed theme, linked when Zed is present
  helix/themes/takumi.toml        Helix theme, linked when Helix is present
  starship.toml                 a link to the prompt in the theme's colours
  pipewire/pipewire.conf.d/60-takumi-quality.conf   studio or balanced sound
  fcitx5/                       the input method's profile, when one is set up
~/.local/share/applications/    Terminal and System monitor by those names (a migration writes them)
~/.local/share/gtksourceview-5/styles/takumi.xml   GNOME Text Editor style scheme, following the theme
~/.config/rclone/rclone.conf    the clouds you signed in to (backups, and OneDrive, Google Drive, Dropbox as folders)
~/.config/gtk-3.0/bookmarks     Files' sidebar; the cloud folders are added here
~/.cache/takumi/cloud/<cloud>   what a cloud folder keeps on this computer
~/.local/share/nautilus/scripts/   the right-click acts Files offers when they are there: Send to…, Send to phone, Make smaller to send, Write to a USB stick
~/.local/share/takumi/voice/    dictation's speech model
~/.local/share/takumi/signature.png   your signature for PDFs, drawn or typed once (docs/documents.md)
~/.claude/skills/takumi, takumi-kata   links to Takumi's skills, when Claude is the assistant

~/.cache/takumi/words/<code>.sh the language's catalogue compiled for the commands, made again when it changes
~/.local/state/takumi/          what Takumi works out for you
  look/                         the drawn look: palette.toml, the app files, the sky picture
  migrations/<file>             one marker per migration this home has run
  migrate.log                   what the last login's migrations did
  notices.jsonl                 what apps said, for Earlier and Today
  intent/transcript.jsonl       what Intent asked for and what you approved (never a key)
  intent/install.log            Claude Code's installer, when the assistant installed it
  update.log                    the last update, step by step
  update-made.log               the last update that was made, kept when a later look finds nothing (takumi debug)
  player                        which app the media keys control
  keyboard.log, language.log    what the last keyboard or language change did
  updates.json                  how many updates wait, and whether one is ready
  reminders.tsv                 your reminders, which come back at the next login
  backup/, share/               the last backup, the disk's last sighting; what came in nearby
  contrast                      the theme high contrast replaced

/var/lib/takumi/                what the computer keeps
  rooms/                        the systems you can start ([atomic-rooms.md](atomic-rooms.md))
  greeter/                      the login screen's copy of your look, and of what it follows of yours: clock.toml (12 or 24 hours, the clock's face) and shell.toml (text size, Reduce Motion), written by lib/greeter.sh
  charge-limit                  the battery's charge limit, for every room
  secure-boot                   Secure Boot was set up with this computer's own keys: every room starts as one signed image
  wifi-country                  the country Takumi last gave the Wi-Fi card, from the time zone
  update-build.log              what the last update prepared on the charger did
  first-start                   a computer nobody owns yet: the setup screen asks its owner at the next start (root's alone)
  erase                         an erase to finish at the next start
  hardware.json                 the fixes each room has, newest twelve
  audio/tuning                  this computer's speaker tuning, from the hardware data
```

## How a home is set up

Every home is set up by its migrations, the first of which copies the
settings in `config/` that the home lacks. They run at every login before niri
starts, so a new account, an old one and one made by the setup disc all end
up the same. `takumi settings reset` puts Takumi's settings back over yours,
keeping what you chose. See [migrations.md](migrations.md).

### Earlier ([earlier.md](earlier.md))

```
shell/apps/earlier.qml, shell/apps/Earlier/      /usr/share/takumi/shell/apps/    Earlier's window, a Quickshell process of its own
default/applications/takumi-earlier.desktop      /usr/share/applications/         Earlier among the apps
default/app-faces/takumi-earlier.svg             /usr/share/takumi/app-faces/     its icon
default/systemd/user/takumi-activity.service     /usr/lib/systemd/user/           app history, once a minute
~/.local/state/takumi/activity.tsv               app history: the app and window in front each minute, 14 days, yours alone, never backed up
~/.local/state/takumi/changes.jsonl              what you changed, a line a change, for takumi undo and Earlier; 14 days, yours alone, never backed up
~/.local/state/takumi/signin-dns                 while a hotel's sign-in page is open: whose Tailscale names are paused (docs/wifi.md)
~/.local/state/takumi/desks.jsonl                how the windows stood, when it changed; kept and let go like app history
~/.local/state/takumi/work-today.json            today's minutes by workspace, for Super+O; started afresh each day
~/.local/state/takumi/clipboard-times.tsv        when each copy was kept
~/.local/state/takumi/earlier/                   what each backup changed, read once: snapshots.tsv, backups.tsv, indexed
~/.config/takumi/app-history-off                 app history turned off
~/.config/takumi/updates                         which versions of Takumi itself updates bring: tested (or no file) or newest
```

<!-- Capture Studio -->
## Capture Studio

```
shell/apps/studio.qml, shell/apps/Studio/   /usr/share/takumi/shell/apps/      the window, run by takumi studio open (qs -p)
default/applications/takumi-studio.desktop  /usr/share/applications/           its app entry: the Palette row "Capture Studio"
default/app-faces/takumi-studio.svg         /usr/share/takumi/app-faces/       its icon
~/.cache/takumi/capture/                    small pictures and measures of each capture, by its path, time and size
$XDG_RUNTIME_DIR/takumi-studio.select       a capture for the open window to select (takumi studio open <file>)
~/Pictures/Screenshots/<name> (blurred).png a screenshot with faces and numbers hidden, beside it
~/.local/state/takumi/studio-faces.log      installing the face finder (python-opencv)
```

See [capture.md](capture.md#capture-studio).

### Ask and routines

```
shell/apps/ask.qml, shell/apps/Ask/   /usr/share/takumi/shell/apps/      Ask, Intent as a window (docs/routines.md); shell/apps/Look and Parts link to the shell's own
default/applications/*.desktop        /usr/share/applications/           Takumi's own apps, as the Palette finds them (Ask)
~/.config/takumi/routines/<name>.toml                                    your routines: the steps as takumi lines, the schedule, which steps ask
~/.config/systemd/user/takumi-routine-<name>.*                           a routine's timer, login service or path unit
~/.local/state/takumi/routines/<name>.json                               how its last run went
```

See [routines.md](routines.md).

### Kata

```
lib/kata.sh, lib/kata-build.sh, lib/kata/project.py, commands/kata/                                              the language and its commands
shell/apps/kata.qml, shell/apps/Kata/ /usr/share/takumi/shell/apps/      its window
default/kata/*.kata                   /usr/share/takumi/default/kata/    the examples
default/kata/project/                 /usr/share/takumi/default/kata/project/   the QML and JavaScript starter
default/kata/folio/                   /usr/share/takumi/default/kata/folio/   the offline KJV reader and text
~/.config/takumi/kata/projects/<id>/                                    project source, title and link to the controls
~/.config/takumi/kata/<name>.kata                                        your katas
~/.local/share/takumi/kata/<name>.json                                   what an app remembers
~/.local/state/takumi/kata/<run>.json                                    a run: its steps and how each goes back; the last 40
~/.local/share/applications/takumi-kata-<name>.desktop                   one you put in the Palette
$XDG_RUNTIME_DIR/takumi-kata.lock     held while one runs
```

See [kata.md](kata.md).

## Move in

```
shell/apps/movein.qml, shell/apps/MoveIn/   /usr/share/takumi/shell/apps/   Move in's window, its own Quickshell instance (movein.md)
default/movein/apps.tsv                     /usr/share/takumi/movein/       the apps people used, and what Takumi has for each
default/applications/*.desktop              /usr/share/applications/        Takumi's own apps' entries (takumi-movein.desktop)
~/.local/state/takumi/movein/               the last move (bring.json), rsync's words (bring.log), the files the old disk could not read
$XDG_RUNTIME_DIR/takumi-movein/             a passwords file on its way to Firefox, in memory only
```

<!-- Computer Health -->
## Computer Health

```
shell/apps/health.qml, shell/apps/Health/   /usr/share/takumi/shell/apps/   the window, run by takumi health open (qs -p)
default/applications/takumi-health.desktop  /usr/share/applications/        its app entry: the Palette row "Computer Health"
default/app-faces/takumi-health.svg         /usr/share/takumi/app-faces/    its icon
~/.local/state/takumi/battery-health.tsv    what the battery holds full, once a day, two years (takumi power battery)
~/.local/state/takumi/health/drives.json    what the disks said of their health when last asked (takumi health disks)
~/Documents/Computer health <date>.txt      a health report, written when asked
$XDG_RUNTIME_DIR/takumi-health/procs        the last look at the processes, for what is busy now
```

See [health.md](health.md).

<!-- Phone -->
## Phone

```
shell/apps/phone.qml, shell/apps/Phone/     /usr/share/takumi/shell/apps/   the window, run by takumi phone open (qs -p)
default/applications/takumi-phone.desktop  /usr/share/applications/        its app entry: the Palette row "Phone"
default/app-faces/takumi-phone.svg         /usr/share/takumi/app-faces/    its icon
lib/phone.sh                               /usr/share/takumi/lib/          texts, notifications, the camera, the clipboard both ways, over KDE Connect's D-Bus
~/Pictures/<phone>/                        photos copied from the phone, never over a file
$XDG_RUNTIME_DIR/takumi-phone.section      the section takumi phone open asked for
```

See [phone.md](phone.md).

<!-- Focus -->
## Focus

```
shell/apps/focus.qml, shell/apps/Focus/     /usr/share/takumi/shell/apps/   the window, run by takumi focus open (qs -p)
default/applications/takumi-focus.desktop   /usr/share/applications/        its app entry: the Palette row "Focus"
default/app-faces/takumi-focus.svg          /usr/share/takumi/app-faces/    its icon
lib/focus.sh                                /usr/share/takumi/lib/          sessions, kinds, the record, the week, the assistant's line
~/.config/takumi/focus/<kind>.toml          your kinds of focus: length, apps, look, do not disturb, who gets through
~/.local/state/takumi/focus/                the session and what it changed, to put back (kept through a restart)
~/.local/state/takumi/focus.tsv             one line a session: when, minutes, intention, what you got done
$XDG_RUNTIME_DIR/takumi-focus               the session now, for anything that shows it
```

See [focus.md](focus.md).

<!-- Vault -->
## Vault

```
shell/apps/vault.qml, shell/apps/Vault/     /usr/share/takumi/shell/apps/   the window, run by takumi vault open (qs -p)
default/applications/takumi-vault.desktop   /usr/share/applications/        its app entry: the Palette row "Vault"
default/app-faces/takumi-vault.svg          /usr/share/takumi/app-faces/    its icon
lib/vault.sh                                /usr/share/takumi/lib/          the list, the secrets, the codes, the sealed copy
~/.config/takumi/vault/vault.json           your logins and codes, without a password or a key in it
~/.config/takumi/vault/secrets/             passwords and keys as files only you read, when no keyring answers
the login keyring (service takumi-vault)    every password, every code's key, the sealed copy's key
~/Documents/Takumi Vault <date>.age         a sealed copy, when you write one
```

See [vault.md](vault.md).

<!-- Sketch -->
## Sketch

```
shell/apps/sketch.qml, shell/apps/Sketch/   /usr/share/takumi/shell/apps/   the window, run by takumi sketch open (qs -p)
default/applications/takumi-sketch.desktop /usr/share/applications/        its app entry: the Palette's sketch, draw, whiteboard, note, signature
default/app-faces/takumi-sketch.svg        /usr/share/takumi/app-faces/    its icon
lib/sketch.sh                              /usr/share/takumi/lib/          where sketches live; their picture drawn with Pillow
~/Pictures/Sketches/<date time>.json, .png a sketch's parts (it reopens editable) and its picture beside them
$XDG_RUNTIME_DIR/takumi-sketch/stamp.png   a sketch's ink, handed to takumi pdf stamp
```

See [sketch.md](sketch.md).

<!-- People -->
## People

```
shell/apps/people.qml, shell/apps/People/   /usr/share/takumi/shell/apps/   the window, run by takumi people open (qs -p)
default/applications/takumi-people.desktop  /usr/share/applications/        its app entry: the Palette row "People"
default/app-faces/takumi-people.svg         /usr/share/takumi/app-faces/    its icon
lib/people.sh                               /usr/share/takumi/lib/          the people kept, the time where each is, birthdays, vCards in and out
default/clock/cities.tsv                    /usr/share/takumi/default/clock/   Takumi's table of cities: the time zone of a town zone.tab does not name, for People and the Clock
~/.config/takumi/people/people.json         the people you keep, yours alone (0600); moved here from ~/.local/share/takumi/people.json at its first reading
~/.config/takumi/people/photos/<id>.jpg     a person's photo (.jpg, .png or .webp): a copy of the picture chosen, yours alone (0600), gone with the person
~/Downloads/<name>.vcf                      a person saved as a vCard; People <date>.vcf for everyone
```

See [people.md](people.md).

<!-- Calendar -->
## Calendar

```
shell/apps/calendar.qml, shell/apps/Calendar/   /usr/share/takumi/shell/apps/   the window, run by takumi calendar open (qs -p)
default/applications/takumi-calendar.desktop    /usr/share/applications/        its app entry: the Palette row "Calendar"
default/app-faces/takumi-calendar.svg           /usr/share/takumi/app-faces/    its icon
lib/calendar.sh                                 /usr/share/takumi/lib/          events, repeats, iCalendar in and out, the calendars followed, alerts
default/systemd/user/takumi-calendar.timer, .service   /usr/lib/systemd/user/   takumi calendar arm after login and twice a day, while an alert waits
~/.config/takumi/calendar/events.json           your events, yours alone (0600)
~/.config/takumi/calendar/calendars.json        the calendars you follow: name, colour, address (0600)
~/.config/takumi/calendar/brought/<id>.ics      a followed calendar copied from a file
~/.cache/takumi/calendar/<id>.ics               a followed calendar fetched from its address
~/.local/state/takumi/calendar/armed.tsv        the alerts set as reminders, and for which moment
~/Documents/Calendar <date>.ics                 your events written out by takumi calendar export
```

See [calendar.md](calendar.md).

<!-- Notes -->
## Notes

```
shell/apps/notes.qml, shell/apps/Notes/     /usr/share/takumi/shell/apps/   the window, run by takumi notes open (qs -p)
default/applications/takumi-notes.desktop   /usr/share/applications/        its app entry: the Palette row "Notes"
default/app-faces/takumi-notes.svg          /usr/share/takumi/app-faces/    its icon
lib/notes.sh                                /usr/share/takumi/lib/          the folder, names from titles, keeping without loss, finding, the Trash
~/Documents/Notes/<title>.md                a note: one plain Markdown file, yours; .txt files there are notes too
~/.config/takumi/notes.toml                 folder = "…" names another folder; not there unless you write it
~/.config/takumi/notes/pinned               the notes kept at the top, one file name a line
```

See [notes.md](notes.md).

<!-- Guide -->
## Guide

```
shell/apps/guide.qml, shell/apps/Guide/     /usr/share/takumi/shell/apps/   the window, run by takumi guide open (qs -p)
guide/                                      /usr/share/takumi/guide/        its pages, in Markdown (docs/writing-the-guide.md)
lib/guide.py, lib/guide.sh                  /usr/share/takumi/lib/          the reader and the search
default/applications/takumi-guide.desktop   /usr/share/applications/        its app entry: the Palette row "Guide"
```

<!-- Grid -->
## Grid

```
shell/apps/grid.qml, shell/apps/Grid/       /usr/share/takumi/shell/apps/   the window, run by takumi grid open (qs -p)
default/applications/takumi-grid.desktop    /usr/share/applications/        its app entry: the Palette row "Grid"
default/app-faces/takumi-grid.svg           /usr/share/takumi/app-faces/    its icon
default/mime/takumi.xml                     /usr/share/mime/packages/       the kind of file a table is
lib/grid.sh, lib/grid/                      /usr/share/takumi/lib/          the folder; the engine: formulas, tables, files, spreadsheets out
~/Documents/Tables/<name>.grid              a table: one plain JSON file, a cell a line, yours
~/.config/takumi/grid.toml                  folder = "…" names another folder; not there unless you write it
~/.local/state/takumi/grid/                 the lock, and what the last sixty changes were, for Undo
```

See [grid.md](grid.md).

<!-- Workshop -->
## Workshop

```
shell/apps/workshop.qml, shell/apps/Workshop/   /usr/share/takumi/shell/apps/   the window, run by takumi workshop open (qs -p)
default/applications/takumi-workshop.desktop    /usr/share/applications/        its app entry: the Palette row "Workshop"
default/app-faces/takumi-workshop.svg           /usr/share/takumi/app-faces/    its icon
lib/workshop/                                   /usr/share/takumi/lib/          what agents say read and recorded, what they leave outside, the lines in their settings
native/terminal/src/world.cpp                   in the terminal's module        the worlds, drawn
$XDG_RUNTIME_DIR/takumi/agents/<session>.events what an agent did, in memory; past/ the last forty that ended; home/<session>/ your settings as they were when it began
~/.local/state/takumi/agents/cleared/           temporary files cleared, for a day
~/.local/state/takumi/agents/connect/           an agent's settings as they were before Takumi's lines went in
```

See [workshop.md](workshop.md).

<!-- Connections -->
## Connections

```
shell/apps/connections.qml, shell/apps/Connections/   /usr/share/takumi/shell/apps/        the window, run by takumi connections open (qs -p)
default/applications/takumi-connections.desktop       /usr/share/applications/             its app entry: the Palette row "Connections"
default/app-faces/takumi-connections.svg              /usr/share/takumi/app-faces/         its icon
default/connections/countries.tsv                     /usr/share/takumi/default/connections/   where each country is drawn on the map
lib/connections.sh                                    /usr/share/takumi/lib/               sockets read into where they go and what they are for
```

It keeps no file: what it shows is read from this computer while the window is open. See [connections.md](connections.md).

<!-- Updates -->
## Updates

```
shell/apps/updates.qml, shell/apps/Updates/   /usr/share/takumi/shell/apps/        the window, run by takumi update open (qs -p)
default/applications/takumi-updates.desktop   /usr/share/applications/             its app entry: the Palette row "Updates"
default/app-faces/takumi-updates.svg          /usr/share/takumi/app-faces/         its icon
~/.local/state/takumi/updates-list.txt        what the last look found, a line a package (takumi update changes)
~/.local/state/takumi/updates-last.json       what the last update brought (takumi update changes --last)
$XDG_RUNTIME_DIR/takumi/update.json           the step an update is on, and how it ended (takumi update watch)
```

See [updates.md](updates.md#the-updates-window).

<!-- Terminal -->
## Terminal

```
shell/apps/terminal.qml, shell/apps/Terminal/   /usr/share/takumi/shell/apps/      the window, run by takumi terminal open (qs -p)
native/terminal/                              /usr/lib/qt6/qml/Takumi/Terminal/    the engine: the QML module Takumi.Terminal, built from C++ (src/boxes.cpp draws the lines and blocks)
default/applications/takumi-terminal.desktop  /usr/share/applications/             its app entry, the default Terminal
default/app-faces/takumi-terminal.svg         /usr/share/takumi/app-faces/         its icon
default/shell/title.bash, title.zsh           /usr/share/takumi/default/shell/     the marks it reads: where a command starts and ends, the folder
~/.cache/takumi/terminal/scratch-<pid>-<n>/   a scratch or sandbox tab's folder, removed when the tab closes
~/.cache/takumi/terminal-engine/              the engine you built yourself, when the system came without one (takumi terminal build --own)
/usr/share/takumi/terminal-build.log          why the installer could not build the engine; gone once it can
```

See [terminal.md](terminal.md).

<!-- Audio Deck -->
## Audio Deck

```
shell/apps/deck.qml, shell/apps/Deck/        /usr/share/takumi/shell/apps/        the window, run by takumi audio open (qs -p)
default/applications/takumi-deck.desktop     /usr/share/applications/             its app entry: the Palette row "Audio Deck"
default/app-faces/takumi-deck.svg            /usr/share/takumi/app-faces/         its icon
```

It keeps no file: what it shows is read from PipeWire and the players while the window is open. See [deck.md](deck.md).

<!-- Pulse -->
## Pulse

```
shell/apps/pulse.qml, shell/apps/Pulse/       /usr/share/takumi/shell/apps/        the window, run by takumi pulse open (qs -p)
default/applications/takumi-pulse.desktop     /usr/share/applications/             its app entry: the Palette row "Pulse"
default/app-faces/takumi-pulse.svg            /usr/share/takumi/app-faces/         its icon
lib/pulse.sh                                  /usr/share/takumi/lib/               /proc read into programs
```

It keeps no file: what it shows is read from /proc while the window is open. See [pulse.md](pulse.md).

<!-- Drop -->
## Drop

```
shell/apps/drop.qml, shell/apps/Drop/         /usr/share/takumi/shell/apps/        the window, run by takumi drop open (qs -p)
default/applications/takumi-drop.desktop      /usr/share/applications/             its app entry: the Palette row "Drop"
default/app-faces/takumi-drop.svg             /usr/share/takumi/app-faces/         its icon
lib/drop.sh                                   /usr/share/takumi/lib/               the page and its server
$XDG_RUNTIME_DIR/takumi/drop/offer            the files offered while a Drop is open, a path a line; gone when it closes
~/Downloads                                   what a phone sends back
```

See [drop.md](drop.md).

<!-- Music -->
## Music

```
shell/apps/music.qml, shell/apps/Music/       /usr/share/takumi/shell/apps/        the window, run by takumi music open (qs -p)
default/applications/takumi-music.desktop     /usr/share/applications/             its app entry: the Palette row "Music"
default/app-faces/takumi-music.svg            /usr/share/takumi/app-faces/         its icon
lib/music.sh                                  /usr/share/takumi/lib/               the library, its pictures, and mpv
~/.cache/takumi/music/index.jsonl             the library, a song a line, read from the songs' tags
~/.cache/takumi/music/covers/                 each album's picture, a 480 pixel square
$XDG_RUNTIME_DIR/takumi/music/                mpv's socket and pid, the queue, and whether it is shuffled
```

See [music.md](music.md).

<!-- Files -->
## Files

```
shell/apps/files.qml, shell/apps/Files/       /usr/share/takumi/shell/apps/        the window, run by takumi files (qs -p)
default/applications/takumi-files.desktop     /usr/share/applications/             its app entry, the inode/directory default
default/app-faces/takumi-files.svg            /usr/share/takumi/app-faces/         its icon
lib/files.sh                                  /usr/share/takumi/lib/               listing, the Trash, copying, moving, renaming
~/.local/share/Trash/                         what was put in the Trash, and info/ records of where it was
~/.config/gtk-3.0/bookmarks                   the folders kept down the side
$XDG_RUNTIME_DIR/takumi-files/peek/           a PDF's page or a video's frame being peeked at
$XDG_RUNTIME_DIR/takumi-peek.*/               quick preview for other apps: the path shown and the arrows sent back
```

See [files.md](files.md).

<!-- Radio -->
## Radio

```
shell/apps/radio.qml, shell/apps/Radio/       /usr/share/takumi/shell/apps/        the window, run by takumi radio open (qs -p)
default/applications/takumi-radio.desktop     /usr/share/applications/             its app entry: the Palette row "Radio"
default/app-faces/takumi-radio.svg            /usr/share/takumi/app-faces/         its icon
lib/radio.sh                                  /usr/share/takumi/lib/               the directory, mpv, kept and heard
~/.config/takumi/radio/kept.jsonl             kept stations, a station a line
~/.local/state/takumi/radio/heard.jsonl       the last fifty stations heard
~/.cache/takumi/radio/                        the directory's lists, kept an hour
$XDG_RUNTIME_DIR/takumi/radio/                mpv's socket and pid, and the station playing
```

See [radio.md](radio.md).

### Agents report back

```
lib/agents.sh                                 /usr/share/takumi/lib/               sessions written, ended ones dropped, an agent's window found
$XDG_RUNTIME_DIR/takumi/agents/<session>.json one running agent: who, where, since when, working, waiting or idle, its window
$XDG_RUNTIME_DIR/takumi/agents/claude-hooks.json  the hooks Claude Code is started with (takumi agent run)
$XDG_RUNTIME_DIR/takumi/agents.json           every running agent, newest first, for the rings in the Core at rest and your work (Super+O): its steps, what it did, files changed
~/.local/state/takumi/agents/limits/claude.json what Claude Code last said is left of its limits; told: which low limits were said already
$XDG_RUNTIME_DIR/takumi/carried.json          where the files are that the Core carries (takumi files carry)
$XDG_RUNTIME_DIR/takumi/next.json             what is on next, for the reading in the Core, worked out again after ten minutes or a change
$XDG_RUNTIME_DIR/takumi/agents/<session>.changed  how many files its last turn changed
```

See [development.md](development.md#agents-report-back).

<!-- Models on this computer -->
## Models on this computer

```
lib/models.sh                                 /usr/share/takumi/lib/               which models fit, getting one, the runtime
default/intent/models.tsv                     /usr/share/takumi/default/intent/    the models offered, with their sizes
default/systemd/user/takumi-models.service    /usr/lib/systemd/user/               Ollama on 127.0.0.1:11439, started when wanted
shell/apps/Ask/ModelsPage.qml                 /usr/share/takumi/shell/apps/Ask/    Ask's Models page
~/.local/share/takumi/models/                 the models downloaded
~/.local/state/takumi/models.log              what installing the runtime said
etc/systemd/user/session.slice.d/10-takumi.conf   /etc/systemd/user/session.slice.d/   the desktop never goes to swap and comes first; an eighth of the memory is kept for it
etc/polkit-1/rules.d/50-takumi-monitors.rules    /etc/polkit-1/rules.d/              a blank monitor is looked for again without a password
etc/systemd/user/niri.service.d/10-takumi.conf    /etc/systemd/user/niri.service.d/    when the kernel has to stop a program, the apps go before niri
etc/systemd/system/user.slice.d/10-takumi.conf    /etc/systemd/system/user.slice.d/    the same share, said by the slice above (and user-.slice.d, user@.service.d)
```

See [intent.md](intent.md#a-model-on-this-computer) and [tuning.md](tuning.md).

