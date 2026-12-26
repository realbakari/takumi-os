# Updates and going back

Update Takumi and your apps when it suits you, and go back to the system you had if you do not like the result.

<!-- words: upgrade software update rollback undo restore point previous version firmware bios room snapshot -->

An update never changes the system you are using. Takumi makes a new one beside it, and you start the new one when you
restart. Your files stay the same in both.

`Super` is the Windows key, or Command on a Mac keyboard. The Palette is the search that opens with `Super+Space`, and
the Core is the bar at the bottom of the screen.

## Update Takumi

Takumi looks for updates once a day. When some wait, the Core shows an arrow with a number. To install them:

1. In the Palette, type `update` and choose **Update Takumi**.
2. When the Core asks **Prepare it?**, press Enter.
3. Type your password. You can keep working while the new system is made.
4. When it is ready, press Enter to restart now, or `Esc` to restart later.

<!-- try: update | Look at updates -->

Nothing restarts the computer by itself. If you choose later, the new system starts the next time you restart.

If the update stops, the Core says why. Usually the disk is too full or the download failed. The system you use has not
changed.

## See what an update changes

The **Updates** app lists each app and part of the system, with its old and new version:

1. In the Core, press the arrow with the number.
2. Read the list. Press **Prepare the update** to start, and follow it there.

After the restart, the same window shows what the update brought.

## Go back to the system you had

<!-- words: undo an update rollback roll back uninstall update previous version broken after update -->

If an update changed something you do not like, start the earlier system again:

1. In the Palette, type `go back` and choose **Go back to the previous system**.
2. Check the date in the question, and press `Shift+Enter` to go ahead.
3. Type your password, and press Enter to restart.

<!-- try: go back system | Go back to the previous system -->

Takumi keeps the newest three systems that worked, and the one you left is among them, so you can come forward again. If
a new system does not start at all, the computer goes back by itself at the next start.

To choose among every system Takumi kept, hold `Space` while the computer starts, and pick one from the menu. In a
terminal, `takumi room list` shows them with their dates.

## Save a restore point

Save one before you try something you may want to undo:

1. In the Palette, type `restore point` and choose **Save a restore point**.
2. Type a name for it, or press Enter to use the date.
3. Type your password.

<!-- try: save a restore point | Save a restore point -->

A restore point holds the system, not your files. It counts as one of the three systems Takumi keeps, so later updates
replace it.

## Prepare updates while the computer charges

Takumi can make the new system in the background, so that only the restart is left:

1. In the Palette, type `update`.
2. Choose **Prepare updates on the charger**.

An update that brings a new version of Takumi itself still waits for you.

## Choose tested or newest versions

You get a new version of Takumi after it has passed every test. To have each one at once, open the **Updates** app and
turn off **Only versions of Takumi that passed every test**.

## Update the firmware

Firmware is the software inside the computer and its devices, such as a dock or a touchpad:

1. Plug in the charger.
2. In the Palette, type `firmware` and choose **Update firmware**.
3. Check the names of the devices, press Enter, and type your password.
4. If the Core asks for a restart, restart when it suits you.

<!-- try: firmware | Update firmware -->

> [!WARNING]
> Keep the computer on and plugged in until the firmware update is done.

## Upgrade from a package-only release

Only an early version of Takumi needs this, and only once. It is for you if `takumi update` never mentions Takumi itself
and the file `/usr/share/takumi/commit` is missing. To upgrade:

1. Restart, to finish any update that is ready.
2. Open a terminal with `Super+Enter`.
3. Run these commands. The `takumi-upgrade` folder must not exist yet:

   ```bash
   git clone --depth 1 https://github.com/realbakari/takumi-os.git "$HOME/takumi-upgrade" &&
     "$HOME/takumi-upgrade/bin/takumi" update --bootstrap
   ```

4. Answer the question and type your password. The terminal says it is including the Takumi desktop and updater.
5. Restart when it is ready.

From then on, update as on the rest of this page. To check the version you run, use `takumi update check`.

## Learn more

- [Back up your files](backups.md): restore points do not hold them.
- [Free up space](drives-and-cloud.md): when an update needs more room.
- [Fix a problem](when-something-is-wrong.md): when something broke after a change.
