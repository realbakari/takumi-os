# Fix a problem

<!-- words: broken not working error help troubleshoot repair crash frozen stuck doctor diagnose support -->

Find what you see below, and try the steps in order. They start in the Palette, the search that opens with
`Super+Space`.

## Something is wrong, but you do not know what

Takumi can check the internet, sound, space, updates, the battery, backups and more:

1. In the Palette, type `something is wrong`.

   <!-- try: something is wrong | Open Check this computer -->
2. Choose **Check this computer** and press Enter. It changes nothing, and says what needs you.
3. If it finds something, type `fix` and choose **Fix what is safe**. Takumi repairs what it can, then checks again.

To see how each part of the computer is, open **Computer Health**.

## The internet does not work

Start with Wi-Fi itself:

1. In the Palette, type `wifi`. If the row says **Turn Wi-Fi on**, press Enter.

   <!-- try: wifi | Show Wi-Fi -->
2. If your network says "sign in to use the internet", press Enter on it. The sign-in page opens.
3. Type `restart wifi` and choose **Restart Wi-Fi**. It asks for your password and joins your network again.
4. If it works but is slow, type `speed` and choose **Test the internet speed**.

More: [Wi-Fi and networks](wifi-and-networks.md).

## There is no sound

It may be off, or going somewhere else:

1. Look at the speaker mark in the Core, the bar at the bottom of the screen. If it is crossed out, press the mute key.
2. Press `Super+I`, then the arrow beside the volume. Choose your speakers or headphones.
3. In the Palette, type `no sound` and choose **Restart sound**.

   <!-- try: no sound | Open Restart sound -->
4. Start the app that was playing again.

More: [Sound](sound.md).

## Bluetooth headphones do not connect

Check that they are charged and not connected to your phone. Then:

1. In the Palette, type `restart bluetooth` and choose **Restart Bluetooth**.
2. Type your password. Takumi connects the devices you trust again.

More: [Bluetooth](bluetooth-and-phones.md).

## The touchpad does not move the pointer

It may be off. Press the touchpad key on your keyboard. If that does not help:

1. In the Palette, type `restart touchpad` and choose **Restart the touchpad**.
2. Type your password.

## A second screen stays black

Check the cable and that the screen is on. Then:

1. In the Palette, type `monitor blank` and choose **A monitor stays blank**.
2. Answer whether you see a picture. Takumi tries smaller sizes until one works.

More: [Screens](screens.md).

## An app does not answer

You can end the app. Work you did not save in it is lost:

1. Press `Super+Alt+Escape`.
2. Choose the row that says **Force quit** and the app's name.
3. Press Enter, and again when it asks.

## An app closed by itself

The Core shows a message with buttons:

- If it says the app "quit unexpectedly", press **See why** to see what stopped. **Copy details** copies a report for
  the people who make the app.
- If it says the app "was closed to free memory", the computer ran out of memory. Close some apps or browser tabs.

To see it again later, type `why an app quit`.

<!-- try: why an app quit | Open Why an app quit -->

## The computer is slow

Find out what is using it:

1. In the Palette, type `what's slow` and choose **What is slowing this computer**. It lists the busiest apps.
2. Close the app at the top, if you do not need it.
3. If memory is nearly full, type `rest tabs` to make unused browser tabs give theirs back.

## The disk is full

Takumi can remove what it no longer needs:

1. In the Palette, type `free up space` and choose **Free up space**.

   <!-- try: free up space | Open Free up space -->
2. Say yes. It removes old downloads, older systems and old logs. It empties the Trash only if you say so.
3. If you need more room, type `what fills my disk`.

## The bar at the bottom is gone or frozen

You can restart the desktop. Your apps stay open:

1. Press `Super+Return` to open the terminal.
2. Type the line below and press Enter.

```
takumi doctor restart desktop
```

## Everything is too small or too big

Change the size from the Palette:

1. Type `bigger` or `smaller`.

   <!-- try: bigger | Open Make everything bigger -->
2. Choose **Make everything bigger** or **Make everything smaller**.
3. Keep the new size when Takumi asks. If you do nothing, the old size comes back in ten seconds.

## You changed something and want it back

Takumi keeps a list of what changed today:

1. In the Palette, type `undo`.

   <!-- try: undo | Show what you can undo -->
2. Choose the change and press Enter.

## An update did not work

Look for the message you see:

- **Update undone, nothing lost**: the new system did not start, so the computer went back to the one that worked.
- **Update not prepared**: the message says why. Your system did not change. Check the internet and type `update` to try
  again.

If the update worked but you do not like it, type `go back` and choose **Go back to the previous system**.

<!-- try: go back previous system | Open Go back to the previous system -->

More: [Updates and going back](updates-and-going-back.md).

## You forgot your password

The recovery code you kept during setup still opens the disk:

1. Restart the computer.
2. When it asks for your password, type the recovery code. The desktop opens.
3. Copy your files to a USB drive.
4. [Install Takumi](installing.md) again and choose a new password.

> [!WARNING]
> Without the password or the recovery code, nobody can open the disk, and its files are lost.

## The lock screen says "Locked for 2 minutes"

This follows ten wrong passwords in a row. Wait two minutes, check Caps Lock, and type your password again.

## Takumi's settings are in a mess

You can put them back to how they came:

1. In the Palette, type `reset`.

   <!-- try: reset settings | Show what you can reset -->
2. To reset one app, choose its row, such as **Reset Terminal settings**.
3. To reset them all, choose **Reset settings to Takumi defaults**.

Your screens, your text size and your own keys stay. Takumi keeps a copy of the settings it replaces.

## The PC does not start from the USB stick

Check these in order when you install Takumi:

1. Turn off Secure Boot in the PC's setup screen. The stick does not start with it on.
2. Choose the stick in the boot menu, not the PC's own disk.
3. Check the download and write the stick again. With Rufus, choose **DD image mode**.

More: [Install Takumi](installing.md).

## Nothing on the screen answers

Try these last, because unsaved work is lost:

1. Hold the power button for about ten seconds, until the computer turns off.
2. Turn it on again.

## You need somebody to help you

Give the helper a report, or let them see your screen:

- For somebody who knows computers, type `debug` and choose **Collect a debug report**.
- For a report anyone can read, type `health report` and choose **Write a health report**.
- To let somebody use this computer from theirs, type `remote help` and choose **Let someone help remotely**. Give them
  the password it shows. A mark stays in the Core until you stop it.

> [!WARNING]
> Give remote help only to a person you know. They can use everything on your screen.

## Learn more

- [Questions people ask](faq.md): short answers.
- [Updates and going back](updates-and-going-back.md): undo an update.
- [Back up your files](backups.md): get a lost file back.
