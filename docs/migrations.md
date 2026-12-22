# Migrations

A migration is a bash file in `migrations/` named by a UTC timestamp:

```
migrations/20261108103000-niri-overrides-file.sh
```

It runs once per home, as the person whose home it is, from `takumi migrate`.
Completion is a marker file, `~/.local/state/takumi/migrations/<filename>`.

## A home is built by its migrations

The first migration, `20261108000000-set-up-home.sh`, is dated before every
other, so a new home runs it first. It copies each setting Takumi ships
(`config/`, installed at `/usr/share/takumi/config`) that the home lacks, never
one it has, draws the first look and starts the phase timer. The migrations
after it change what earlier versions shipped. There is no separate first-run
step and nothing in `/etc/skel`: an account made before Takumi was installed,
after it, or by the setup disc ends up the same. `takumi settings reset` is
the one way to put Takumi's settings back over yours: niri's, Takumi's own, the
terminal's and the shell's at once, or one app's with
`takumi settings reset <app>`, where `<app>` is a folder in `config/` (`gtk` is
`gtk-3.0` and `gtk-4.0` together). Typing "reset" in the Palette shows a row for
each ("Reset Terminal settings", from `commands/palette/settings`), a
conversation in the Core. Yours go aside as `~/.config/<app>.bak-<time>`, and
what you chose stays: niri's overrides and screens, the phase clock, text size
and night light. A folder that already matches Takumi's is left alone, and the
last line says how many files were put back and where yours went. Backups stay
as they are set up (`backup.toml`). Undo, where Ask or an agent ran it, brings
yours back from the folders kept aside (`takumi settings reset --back <time>`,
[undo.md](undo.md)).
`takumi settings reset --diff [app]` changes nothing: it prints a unified diff
from your files to Takumi's for that app, or for the four a full reset covers,
leaving out what a reset keeps and files Takumi does not ship.

## Rules

- Idempotent. A migration may be interrupted and re-run.
- As the user. Privileged work calls a `takumi` command that uses `sudo`.
- Narrow. One change, named by the filename.
- Never destructive to a file the user may have edited; copy it aside with a
  `.bak-<timestamp>` suffix first.
- Runs under `bash -euo pipefail` whatever its own first lines say: the first
  command that fails ends it.
- Exit 75 means "not yet": something it needs is not there (a package not
  installed yet). It leaves no marker and is tried again next time.

## The queue

`takumi migrate` runs the pending migrations strictly in filename order, so a
migration can count on every one before it having finished.

- Exit 0 writes the marker and the next one runs.
- Exit 75 stops the queue quietly. The ones after it wait, nothing is said,
  and the whole queue is tried again next time.
- Any other exit stops the queue. That migration gets no marker, the ones after
  it wait, the failure goes to the log with its exit code, and the Core says
  once "A settings update could not finish: <name>. Takumi tries again at your
  next login." (the name without its timestamp, as words). Failing again at
  later logins is not said again; the name of the one that failed is kept in
  `~/.local/state/takumi/migrations/failed` until it succeeds.
- `takumi migrate` itself exits 0 either way, so a migration that fails never
  stops a login, an update or the installer.

Before the first migration runs, if pacman's lock `/var/lib/pacman/db.lck` is
there (an update is installing packages), `takumi migrate` waits up to 60
seconds for it to go, then goes on.

`takumi migrate --check` lists every migration with what it is: `done`,
`failed` (the last run stopped on it), `waiting` (it exited 75) or `pending`.

## When they run

- At every login, before niri starts: `takumi session start` runs
  `takumi migrate`, writing what it did to `~/.local/state/takumi/migrate.log`,
  so a new account's first frame is already Takumi's.
- The installer's `50-user.sh` runs them for the person installing.
- `takumi update` runs them after an update in place, and with rooms stages
  the pending list before the restart.
- `takumi migrate --pending` lists what would run, exit 0 if anything.
- `takumi migrate --check` lists them all, done, failed, waiting or pending.

## Template

```bash
#!/usr/bin/env bash
# Migration: <one line on what and why>
set -euo pipefail

target="$HOME/.config/niri/takumi/overrides.kdl"
[[ -f "$target" ]] && exit 0
mkdir -p "$(dirname "$target")"
printf '// Your niri overrides. Loaded last, wins.\n' > "$target"
```
