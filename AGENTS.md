# Working in this repo

Takumi OS is one repository that becomes an operating system. Read
`docs/00-vision.md` and `docs/where-things-live.md` before changing anything.

## Rules

- Every command is `commands/<group>/<name>`, run as `takumi <group> <name>`,
  and starts with the ABOUT block described in `docs/commands.md`. No ABOUT
  block, no command. `bin/` holds only the router.
- Scripts are bash, `set -euo pipefail`, and must pass `./test/run` (which runs
  `bash -n` and shellcheck when present).
- Nothing in `commands/` writes outside `$HOME`, `$XDG_RUNTIME_DIR` or
  `/var/lib/takumi` without `sudo`, and every sudo call names the file it
  touches in a comment.
- `config/` is what a home starts with; the first migration copies it in.
  Changing it does not change existing homes: write a migration in `migrations/`.
- Themes are data, never code. A theme folder holds `theme.toml`, an optional
  `sample.png` and an optional `skies/` of pictures. Nothing executable.
- Docs describe the system as it is in this tree. When a doc and the code
  disagree, fix one in the same change.
- Takumi is its own design. Do not copy code, UI, naming or file layouts
  from other distributions; if a pattern is borrowed from an upstream tool's
  documentation, link that tool's docs and nothing else.

## Verification for every implementation

- Exercise the changed workflow end to end. Check the result, including
  relevant failure and cancellation paths. Run the affected test suites.
- For visual changes, inspect the running UI at normal size and zoom in
  on every changed surface. Check alignment, contrast, clipping, typography,
  focus and interaction states in light and dark themes and narrow layouts.
- Review every affected icon at its smallest supported size, in context
  and enlarged at least 4× from the vector source. Check silhouettes,
  joins, highlights and shadows. A shared tile change affects the whole set.
- Fix defects and repeat the affected checks. Report what was verified
  and any remaining limits. Remove temporary files created for the review.

## Layout, in one breath

`bin/` the router, `commands/` every command, `lib/` shared bash, `install/` the
installer and package lists, `config/` what a home starts with, `default/`
Takumi's system files, `etc/` settings added to `/etc`, `shell/` the Quickshell
desktop (Sky, Core, Lock, Hands, Setup) and, in `shell/apps/`, the windows of
Takumi's own apps, `native/` the little C++ Takumi builds (the terminal's
engine), `themes/`, `migrations/`, `packaging/` the Arch packages, `preview/` a
picture of the design, `guide/` for people, `docs/` for people changing Takumi,
`test/`.
