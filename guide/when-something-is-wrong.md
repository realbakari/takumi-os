# When something is wrong

Start with what you see. Each section below is a symptom, then what to try,
in the order most likely to help. Nothing here needs a terminal unless a
section says so.

## First, let Takumi look

`Super+Space`, type `something is wrong`, and press Enter on **Check this
computer**. It checks the internet, sound, free space, updates, the services
that keep the desktop running, the clock, the battery, your backups and more.
It only looks, and says what it found in one sentence: "All fine", or what
needs you, the most pressing first. When Takumi can mend some of it, **Fix what
is safe** appears beside it: it tries, checks again, and says what it fixed.

![Something is wrong](../docs/screens/doctor.jpg)

The row that starts with **Last check** opens the full report afterwards.

## Is my computer ok?

Type `health` or `is my computer ok` and open **Computer Health**. At the
top it says in one sentence how the computer is: "All good", or how many
things need you and the first of them. Below, each part has a line: the
battery and how much it still holds compared with new, how full the disk is,
updates, backups, the firewall and the screen lock, temperatures and fans,
what is using memory and the processor right now, and the disks. Grey is
fine, amber waits on you, and red means something failed. Each part has
what to do about it: **Free up space**, **Back up now**, **Turn on**.

When something needs you, **Fix what's safe** mends what Takumi
can, in the window, one step at a time.

`battery health` opens it at the battery, with a line of how much it held
over the months; `what's slow` at what is using the computer.

## The internet does not work

- Run **Check this computer** first. If Wi-Fi was left off, **Fix what is
  safe** switches it on, and a hotel or café sign-in page in the way is named.
- Type `wifi not working` and press Enter on **Restart Wi-Fi**. It restarts
  the wireless card and joins your network again. It asks for your password.
- Type `speed` and press Enter on **Test the internet speed** to see whether
  the connection is slow rather than gone. It takes about 20 seconds.

More in [Wi-Fi and networks](wifi-and-networks.md).

## There is no sound

- Look at the speaker mark in the capsule: a struck speaker means muted.
  Press the mute key, or click the marks to open Quick settings and click
  the speaker at the left end of the sound level.
- Sound may be going somewhere else. `Super+I`, then the arrow beside the
  sound level, lists where it can go: speakers, headphones, a screen.
- Type `no sound` and press Enter on **Restart sound**. An app that was
  playing may need to start again.

More in [Sound](sound.md).

## Bluetooth headphones will not connect

Type `bluetooth not working` and press Enter on **Restart Bluetooth**. It
restarts Bluetooth and connects the devices you trusted again. It asks for
your password. More in [Bluetooth and phones](bluetooth-and-phones.md).

## An app is stuck

Press `Super+Alt+Escape`, or type `force quit`. Every app with a window is
listed: Enter on **Force quit** and the app's name ends it. Unsaved work in
it is lost, and the row says so before you choose.

## An app quit by itself

The capsule says the app "quit unexpectedly" with two buttons. **See why**
shows what stopped and when. **Copy details** copies the report, to send to
whoever makes the app.

With Claude Code, Codex or OpenCode on the computer there is a third, **Ask an
agent**: it looks for the cause and tells you what to do in plain words. It asks
you first, and it changes nothing until you agree. Later, type `why an app quit`
in the Palette.

If the capsule says instead that an app "was closed to free memory", the
computer ran out of memory and closed it so the rest could keep going.
Closing a few apps or browser tabs helps. Several apps closed at once are
one notice, such as "Spotify and 2 more were closed to free memory".

## The capsule or the background is gone or frozen

Type `restart` and press Enter on **Restart the desktop**. The capsule, the
background and the lock screen start again. Your apps stay open.

If the capsule does not answer at all, press `Super+L` to lock the screen,
then unlock it. If that does not help, see the last section on this page.

## You changed something and want it back

Type `undo` in the Palette and press Enter on the change. More in
[Finding things](finding-things.md#put-back-something-you-changed).

## Everything is too small or too big

Type `bigger` or `smaller` in the Palette. A change to the screen goes back
by itself after a few seconds unless you keep it, so a size you cannot read
undoes itself. To change only the text, type `text bigger`. More in
[Screens](screens.md).

## The computer is slow or the disk is full

- **Check this computer** says how much space is free; when it is short,
  **Fix what is safe** removes old downloaded updates.
- Type `free up space` for **Free up space**. It removes old downloaded
  updates, older systems and old logs, and empties the Trash only if you
  say so. It asks once before it starts, and your files are not touched.
- With less than 6 GB of memory, apps you left a while ago rest by themselves
  when it runs short, and go on where they were when you come back. **Pulse**
  says which, and has the switch.
- Type `what's slow` to open Computer Health at **Memory and processor**:
  what is using the processor and memory right now, by app, and how full
  the memory is. `Super+Space` and `btop` shows every process.

## An update did not work

If the new system did not reach its login screen, the computer goes back to
the one that worked on its own, and says so once after you log in: "Update
undone". Nothing you made is lost.

If an update failed while it was being prepared, the capsule says why in
words, such as the download servers not answering, and offers to try again.
The system you are using is never touched by a failed update.

If the update worked but you do not like it, type `go back` and press Enter
on **Go back to the previous system**. It asks first. More in
[Updates and going back](updates-and-going-back.md).

## You forgot your password

- On a computer with an encrypted disk, the screen that asks for the disk's
  password at the start also takes the recovery code you wrote down during
  setup, with or without its dashes.
- After ten wrong passwords in a row the account waits two minutes before it
  takes another. The lock screen says "Locked for 2 minutes". Wait, then try
  again.
- Once you are in, type `password` and press Enter on **Change your
  password**. It changes the password for logging in, the lock screen and
  the disk together.

More in [Privacy and security](privacy-and-security.md).

## Settings got into a strange state

Type `reset`. **Reset settings to Takumi defaults** puts Takumi's settings
back and keeps what you chose: your screens, your own key bindings, your
phases and your text size. A row for each app (for example "Reset Terminal
settings") puts back just that one.

## Asking for help

Type `debug` and press Enter on **Collect a debug report**. It puts the
computer's model, versions, the system in use, how the last update went,
the last app that quit, the memory, what the kernel and its drivers say,
warnings and recent logs into one file, says where the file is, and Enter copies its path. Passwords, keys and
Wi-Fi passphrases are left out, and nothing is sent anywhere: send that
file to whoever is helping you.

Computer Health's **Health report** writes a shorter file anyone can read:
how each part of the computer is, in words, and the last check. It leaves
out your name, network names and serial numbers, unless you tick
**Include serial numbers** for a warranty claim.

If someone you trust is helping from far away, type `remote help`. They see
your screen and can use it with a one-time password until you stop it, and
the capsule shows a mark the whole time.

## Nothing on screen answers

Hold the power button for a few seconds to turn the computer off, then turn
it on again. Work you had not saved in the last moments may be lost, so use
this last. If a new system does not come back to its login screen, the
computer starts the last one that worked.
