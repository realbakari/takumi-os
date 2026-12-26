# Watch coding agents

See what Claude Code, Codex, OpenCode or Gemini CLI does on your computer, answer it when it waits, and undo its
changes.

<!-- words: claude code codex opencode gemini cli workshop ai programming developer git snapshot limits usage ledger -->

A coding agent is a program that writes and runs code for you. The Workshop is the window that shows all of them.

## Open an agent

Takumi can install and open three agents:

1. In the Palette, the search that opens with `Super+Space`, type `coding agent`. `Super` is the Windows key, or Command
   on a Mac keyboard.
   <!-- try: coding agent | See the coding agents -->
2. Choose **Open Claude Code**, **Open Codex** or **Open OpenCode**, and press Enter.
3. The first time, press Enter to install it. Codex and OpenCode ask for your password.
4. Sign in when the agent asks. It opens in a terminal, in the `Work` folder in your home folder.

## See what an agent does

The Workshop shows running agents by itself, even ones you started in another terminal:

1. In the Palette, type `workshop` and choose **Workshop**.
   <!-- try: workshop | Open the Workshop -->
2. Look at **Worlds** for a picture of each project, or **Pages** for the changed lines and commands.
3. If an agent waits for you, choose **Go to it**. Its window comes forward so that you can answer.

An agent you started yourself shows only its folder, processor use and memory at first. To see its commands and changes,
choose **Connect it**, then confirm. This adds a few lines to the settings of Claude Code, Codex or Gemini CLI. To take
them out, type `takumi agent disconnect claude` in the Terminal, with the agent's name.

## Undo an agent's changes

Takumi keeps a copy of the project folder after each change that a connected agent reports. To go back:

1. In the Workshop, choose the project.
2. Drag along the bar at the bottom to the moment you want. Both views show the files as they were.
3. Choose the button that begins with **Put** and ends with **back to here**.

To change your mind, choose **Undo**. Files that your project tells Git to ignore are not kept, and very large folders
are not kept at all.

In the Terminal, open the project folder and type `takumi agent back`. The folder returns to how it was before the
agent's last turn.

If an agent changed a Takumi setting, type `undo agent` in the Palette and choose **Undo what an agent changed**.
<!-- try: undo what an agent changed | Undo an agent's setting -->

## Stop every agent

If something goes wrong, stop them all at once:

1. Press `Super+Alt+.`. Every agent stops, with everything it started, and so does Hands.
   <!-- try: stop every agent | Stop every agent -->
2. Look at what happened in the Workshop.
3. In the Palette, type `agents` and choose **Let the agents go on** or **End every agent**.

Stopping cannot call back something already sent. Ending an agent can cut an installation short.

## See how much of your plan is left

Claude Code and Codex have limits that start again after some hours or days. The Workshop shows what is left, when it
starts again, and when it would run out at the present speed.

The Core, the bar at the bottom of the screen, warns you when a tenth is left. The figures are as old as the agent's
last answer. For Claude Code, connect it first. OpenCode and Gemini CLI do not give any figures.
<!-- try: agents have left | See what is left -->

## Clean up after an agent

An agent can leave temporary files or programs running. In the Workshop, they circle the project as rocks and moons.
Press one to see who made it, then choose **Clear** for a file or **Quit** for a program. Cleared files are kept for a
day.

## Control agents from the Terminal

These commands are for people who work in the Terminal:

| Command | What it does |
|---|---|
| `takumi agent list` | shows the agents running now |
| `takumi agent ledger` | shows what every agent did today |
| `takumi agent limits` | shows what is left of your plan |
| `takumi agent turns` | lists the kept copies of the folder you are in |
| `takumi agent back 3` | returns the folder to copy 3 in that list |
| `takumi agent grants` | lists what agents may do without asking |
| `takumi agent open claude --pen` | shuts Claude Code in with its own folder |
| `takumi agent tree login-fix` | gives an agent its own Git branch and folder |

With `--pen`, the agent cannot read your documents, passwords or other projects. It can still use the internet.

## Learn more

- [Ask Takumi to do something](the-assistant.md): change settings on this computer with a sentence.
- [Let Hands use the computer](hands.md): give a task in any app and watch it.
- [Go back to an earlier moment](earlier.md): get back a file that no agent changed.
