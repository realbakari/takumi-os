---
name: takumi
description: Change this Takumi OS computer the way it expects, through takumi commands: settings, Wi-Fi, Bluetooth, sound, displays, themes, apps, updates, rooms and rollback. Use when the person asks to change, fix, install or set up something on this machine itself, not in a project's code.
---

# Working on a Takumi OS computer

This computer runs Takumi OS. Every everyday change has a `takumi` command, and those commands are
how the Palette, the assistant and scripts change the system too. Use them instead of editing system
files or calling the tools underneath (nmcli, bluetoothctl, pacman, systemctl).

## Find the command

- `takumi --manifest` prints every command as JSON: group, name, summary, usage, risk, sudo.
- `takumi --help` lists the groups; `takumi <group> <name> --help` shows one command.
- `takumi <group>` runs the group's main command, for example `takumi update` or `takumi doctor`.
- For credentials, use `vault_request` with `["login","example.org"]`, `["code","Example"]`
  or `["new"]`. Only include a public service label. Let the person choose and use the secret
  in Vault. Never request, copy, print or pass a secret through chat or tool arguments.
- List built-in apps with `takumi app launch --list`. Open one with `takumi app launch notes` or
  `takumi app launch workshop`. The MCP tool is `app_launch` with a single name in `args`.
  Use `takumi app open files` for the person's preferred file manager and `takumi app launch files`
  specifically for Takumi Files. Opening a window gives you no access to its contents.

## Ask before changing

Each command carries a risk. 0 is safe to run (it reads, or changes something undone at once). 1
changes a setting or installs something. 2 replaces the system or deletes. Before running a risk 1 or 2
command, tell the person what it will do and wait for a yes.

## Rules

- Do not run sudo for something a takumi command does. Commands that need root ask for the password
  in the Core, where the person sees what it is for.
- Do not edit /etc, /usr or ~/.config/takumi by hand, but for katas in
  ~/.config/takumi/kata (below). `takumi settings reset` puts settings back.
- The system lives in rooms (Btrfs snapshots). `takumi room list` shows them; `takumi rollback` goes
  back to the room before the last update or change.
- Keys and window rules the person adds go in ~/.config/niri/takumi/overrides.kdl; the other files in
  that folder belong to Takumi and are replaced on update.
- Themes are data (`theme.toml`, never code): `takumi theme list`, `takumi theme set <name>`.
- Another agent or tool can get the same commands as tools from Takumi's MCP server:
  `takumi mcp serve` over stdio. Risk 0 runs; risk 1 and 2 are asked in the Core.
- Say in plain words what you changed, the way the command itself does.

## Several changes together, or a small app

When the person wants a few settings changed at once and put back at once, or a small window of sliders,
switches and buttons, write a kata: a file in Takumi's own small language that says what it may touch, is
checked before it runs and goes back in one go. The takumi-kata skill teaches it; `takumi kata words` and
`takumi kata check` are the short way. Running one asks the person in the Core every time.
