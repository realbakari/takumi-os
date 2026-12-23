# Updates and going back

This page covers keeping Takumi up to date, going back when an update is not
what you wanted, restore points, firmware, and backups of your own files.
Updates never change the system you are using: each one is prepared beside
it, and the one you had stays one restart away.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Update | Software Update | Windows Update | `update` in the Palette, when you choose |
| Undo an update | Time Machine | System Restore | "Go back to the previous system" |
| Save the system before a change | a Time Machine backup | a restore point | "Save a restore point" |
| Back up your files | Time Machine | File History | "Set up backups" |

## Update Takumi

Takumi looks for updates by itself once a day, on a network that is not
metered (a phone's hotspot is skipped). When some are waiting, the Core says
"Updates are ready: 42 · Press to update", once a day at most. Do not disturb
holds it like any other message.

To update, press `Super+Space` and type `update`. The row says how many are
waiting and names the ones you know: "Update Takumi · 42 waiting · Firefox
and the Takumi kernel among them · yours is not touched until you restart". When nothing
is waiting it says "No updates waiting". Press Enter to check again and verify the desktop.

Enter on the row starts it. The Core asks "Prepare it?", then for your
password, then shows each step under the row. At the end it asks whether to
restart now. Enter says yes to each; Esc means later: the new system starts the next time you
restart, and the Palette shows "Restart to use the update" until then.

### See what changes, and watch it happen

Press the arrow and number in the bar (or type `what changes` in the
Palette) to open **Updates**. Before you update it lists every change:
Takumi's own, each in a sentence, then your apps, the system and the
libraries underneath, each with its old and new version, and "major" where
the first number changes. Press **Prepare the update** there and the window
shows the update as it is made: each step, with the one it is on lit, every
package filling in as it downloads and installs, and how long it has taken.
When it is ready, **Restart now** is the one button. After the restart, the
window shows what the update brought.

In a terminal, `takumi update changes` prints the same list, and
`takumi update watch` shows an update being prepared, live.

Nothing restarts your computer by itself. While an update is prepared, the
computer does not go to sleep on its own; closing the lid still sleeps it.

An update brings a new version of Takumi itself too, when there is one: the
row names "Takumi itself" first, and it arrives in the new system with
everything else, so going back undoes it.

You get a version of Takumi only after it has passed every test. To have each
one the moment it is written instead, turn off **Only versions of Takumi that
passed every test** at the foot of the Updates window, or type `newest` in the
Palette. Turning it on again never takes your system back: it waits until the
tested version has caught up.

Run `takumi update` to include desktop changes. Background preparation
waits when a new version of Takumi is available. If a previous update is
already prepared, restart to finish it and run `takumi update` again.
If Takumi cannot fetch the desktop, the update stops before installing
packages. Your local changes are preserved.

After a desktop update, look for **Desktop loaded** and the seven-character
build number. Run `takumi update check` to see the running build again.
If it reports a different build installed, sign out and back in.
“Running desktop unverified” means the check could read the installed
build but could not confirm which desktop is on screen. Run the check
again from a terminal in your desktop session.

## Upgrade from a package-only release

An early release can finish a full package upgrade without installing a
new desktop. If `/usr/share/takumi/commit` is missing and `takumi update`
goes straight from the snapshot to packages without checking Takumi itself,
use this one-time upgrade on a computer with rooms.

Finish any already prepared update by restarting first. From a terminal,
get a clean copy of Takumi and use its updater as your regular user.

```bash
git clone --depth 1 https://github.com/realbakari/takumi-os.git "$HOME/takumi-upgrade" &&
  "$HOME/takumi-upgrade/bin/takumi" update --bootstrap
```

The destination must be new. The updater asks before preparing a room,
then asks for your password to build it. Look for “Including the Takumi
desktop and updater” followed by the build number. Restart when ready.
After login, `takumi update check` shows the running build. Future updates
use `takumi update` as usual.

## A new system beside yours

An update does not change the system you are using. It copies it, puts the
updates into the copy, and the next start tries the copy. Takumi calls each
of these systems a **room**. Your files are not inside a room: they stay the
same whichever system you start.

If the new system reaches your desktop, it becomes the one the computer
starts. The one before it is kept, so you can go back.

## If a new system does not start

You do not need to do anything. The new system is tried once. If it never
reaches the desktop, or does not start at all, the next start is the system
you had. After you log in, the Core says what happened in one sentence, such
as "Update undone: the desktop did not start; you are on Sun 8 Nov 09:30,
nothing was lost."

## Go back to yesterday's system

If an update changed something you do not like, type `go back` in the Palette
and choose "Go back to the previous system". Enter on the row starts it,
and the Core names the system it will start, such as
"Go back to the system from Mon 9 Nov 10:00?", asks for your password, then
offers to restart. Going back is a big change, so that first question has no
default answer: Enter alone does nothing, `Shift+Enter` goes ahead, and Esc
changes nothing. Your files stay as they are, and the system you leave is
kept, so you can come forward again.

"Show systems you can go back to" lists every one kept, with "in use" and
"next" marked. To start one of them, hold `Space` while the computer starts
and choose it in the menu, or run `takumi room use <name>` in a terminal.
The newest three good systems are kept; `takumi room pin <name>` keeps one
for good.

From a terminal: `takumi rollback` and `takumi room list`.

## Save a restore point before trying something

Before you try something you may want to undo, type `restore point` and
choose "Save a restore point". The Core asks for a name, such as "Before
trying Docker"; Enter alone names it by the date. It asks for your password,
then says "Restore point saved". "Go back to the previous system" starts the
newest restore point first. Restore points count among the three systems
kept, so three updates later one is gone unless you pin it.

From a terminal: `takumi room snapshot "Before trying Docker"`.

## Prepare updates on the charger

Type `update` and choose "Prepare updates on the charger". Then, while the
computer is plugged in, online and not on a metered network, Takumi builds
the next system in the background. When it is done the Core says "Update
ready · restart to use it". Unplugged halfway, the build stops and tries again
later. It is off until you turn it on.

## When an update fails

Takumi says why in one sentence and offers the fix when there is one: "There
is not enough space on the disk for the update. Free up space now?", or "The
download servers did not answer. Try again?" Nothing changes on the system
you use. [Files and drives](files-and-drives.md) says more about freeing up
space.

## Update the firmware

The firmware of the computer and some of its devices (the BIOS, a dock, a
touchpad) is updated from the Palette: type `firmware` and choose "Update
firmware". It works only on the charger, never while an update is being
prepared, names every device in one question, and asks for your password.
Keep the computer on and plugged in until it is done. Some devices finish at
the next start: the Core says "Restart when it suits you to finish", and the
start shows "Putting the update in place". If it fails, the devices keep the
firmware they had.

## Back up your files

Updates and restore points are for the system, not your files. For your files,
type `backup` in the Palette and choose "Set up backups", or one of the rows
under it: "Back up to" a USB disk that is plugged in, or to Google Drive,
Dropbox, OneDrive, pCloud or Box. A cloud signs in through your browser.

Setup ends on a card with **your backup key**: 32 digits in eight groups of
four, and a code your phone's camera can keep. Your backups are encrypted on
this computer before they leave it, and nobody can open them without the
key. Write it down or take a photo, and keep it away from the computer.

Then your whole home folder is backed up every hour while the computer is on
the charger. Every hour of the last day is kept, every day of the last month,
and every week before that. "Back up now" does it at once, on battery too.
"Choose what is backed up" opens the list of folders that are left out, such
as caches and the Trash. A disk formatted for a Mac cannot hold backups yet,
and only one place at a time is possible.

## Get files back from a backup

Type `restore` and choose "Restore files from a backup". Your backups open in
Files, one folder per backup, named by its date and time, each holding your
home folder as it was. Copy back what you need. Nothing in them can be changed
by accident. They close by themselves after four hours, or with "Close your
backups".

On a new computer, choose the same disk or cloud in "Set up backups". The Core
says whose backups are there, asks for their backup key, and goes on with
them.

Lost the key card? "New backup key" makes a new one, shown once; the old key
stops opening your backups.
