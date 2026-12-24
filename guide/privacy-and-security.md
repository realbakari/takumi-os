# Privacy and security

This page covers locking the computer, your password, your finger, the
encrypted disk, why the computer sometimes asks for your password, the
firewall, Secure Boot, the microphone and camera, and what Takumi sends over
the internet. Type `security` in the Palette to see what this computer can do.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Lock the screen | `Ctrl+Cmd+Q` | `Win+L` | `Super+L` |
| Change your password | Users & Groups | Sign-in options | "Change your password" in the Palette |
| Unlock with a finger | Touch ID | Windows Hello | "Unlock with your finger" |
| Encrypt the disk | FileVault | BitLocker | always on, from the install |

## Lock the screen

Press `Super+L`, press the lock button at the top of Quick settings
(`Super+I`), or type `lock` and choose "Lock screen". The screen also locks by
itself after some minutes without use, and right before the computer sleeps;
[Power and battery](power-and-battery.md) says how to change the minutes.

![The lock screen](../docs/screens/lock.jpg)

The lock screen shows the time, the date, your picture and name, and one
field. Type your password and press Enter; typing goes straight to the field.
Open Quick settings and choose the person button to change the picture.
Select a photo in Files, check the circular crop and choose **Use picture**.
To clear your photo, choose the bin and confirm **Remove**.

Along the bottom it shows playback controls without track or artist names,
the keyboard layout when you have
more than one (a press moves to the next, so your password goes in the layout
you made it in) and the battery. When your typing comes out in capitals, it
says "Caps Lock is on".

After ten wrong passwords in a row, the account waits two minutes before it
takes another, and the lock screen says "Locked for 2 minutes".

## Your password

One password does everything: it opens the disk when the computer starts, the
login screen, the lock screen, the login keyring, and the approvals the system
asks for.

To change it, type `password` and choose "Change your password". The Core asks
for your password, then the new one twice. The new one needs six characters
or more. It changes for your account, the disk and the
login keyring at once, and your recovery code keeps working.

## The login keyring

Apps keep their own passwords, such as a mail account's, in the login
keyring. It opens with the password you type at the login screen, so no app
asks for it. After a start, nothing was typed at the login screen, so the
keyring opens the first time you unlock the lock screen with your password;
before that, an app that needs it asks once.

## Unlock with your finger

On a computer with a fingerprint reader, type `fingerprint` and choose
"Unlock with your finger". The Core draws a fingertip, and each time you
touch the sensor the next ridge lights up, so you can see how far along it
is ("3 of 8"). If a touch does not count, the drawing gives a small shake and
the words say what to do, such as "Lift your finger, then try again". When
every ridge is lit, it says "Fingerprint saved · unlock and approve with it";
press **Lock and try it** to try it on the lock screen. The first time it
asks for your password once. Enter on the row again adds another finger.

Your finger then unlocks the lock screen, where a finger mark sits under the
field, and answers approvals that apps ask for. Typing your password still
works at once. Your finger does not work at the login screen after a start,
for Takumi's own changes in the Core, or with the lid closed. After three
wrong fingers it asks for your password. "Stop unlocking with your finger"
removes your fingerprints.

## The encrypted disk and the recovery code

The disk is encrypted from the install: someone who takes the computer gets
nothing from it. When the computer starts, it asks for your password under
the 匠 tile, then opens your desktop without a second login.

If you forget your password, type the recovery code instead, with its dashes
or without. You get the code at the end of the install; to make a new one,
type `recovery code` and choose "New recovery code". See
[Installing Takumi](installing.md#your-recovery-code).

On a computer with a security chip (TPM 2.0) and Secure Boot on, "Open the
disk by itself" lets the chip open the disk at the start, and the login
screen asks for your password instead. It asks for your password before it
changes anything. Your password and the recovery code still work. A password at
every start is still the stronger choice.

## When the computer asks for your password

When an app or a Takumi command needs to change the system, such as opening a
disk, adding a printer, updating firmware or changing the firewall, the Core
asks for your password in the lock screen's field, above everything else. Its
title says what is being done: "Updating Takumi needs your password". Nothing
opens a separate window, and nothing writes the password down. Esc says
no. If your finger is set up, an app's approval asks for it first, for ten
seconds, then for the password.

## The firewall

Takumi turns away connections that other devices start, and lets out what
this computer starts. A café's Wi-Fi cannot reach anything you never meant to
offer. Type `firewall` to see how it stands, such as "Firewall · On · 1 app
allowed".

When an app needs to be reached, such as LocalSend receiving a file, it has a
row: "Allow LocalSend". The Core says what the app does, asks you, then asks
for your password. "Block LocalSend" closes it again. "Turn the firewall off"
asks first and keeps your rules for when it is on again.

## Secure Boot

With Secure Boot on, the computer starts only what this computer's own keys
signed. Type `secure boot`:

- "Secure Boot is on" says so.
- "Turn on Secure Boot" with "Off · Enter shows how": in the firmware's
  settings, under Secure Boot, choose "Reset to Setup Mode" or "Clear All
  Keys", keep Secure Boot on, then come back. It offers to restart straight
  into those settings. If the firmware kept its old keys, open it again: it
  says what to look for. If Takumi does not start afterwards, turn Secure Boot
  off in the firmware's settings; your files are not touched.
- "Turn on Secure Boot" with "The firmware is ready": Takumi makes this
  computer's own keys and signs itself with them: every system you can go
  back to becomes one signed file, so going back still starts with Secure
  Boot on. With Windows on the computer, it says first that BitLocker may ask
  for its recovery key once. Microsoft's keys stay, so Windows and graphics
  cards keep working.

Making the keys is a big change, so its question, "Make this computer's own
keys and sign Takumi with them?", has no default answer: Enter alone does
nothing, `Shift+Enter` goes ahead, and Esc changes nothing. The keys are made
on this computer and never leave it.

## The microphone and camera

While any app records the microphone, a microphone mark sits in the capsule
at the bottom of the screen with words such as "Studio · microphone · 4:12":
who is listening, and for how long. A click on it opens the microphone rows.
When a window fills the screen and the capsule steps away, a small pill with
the same mark stays. While an app uses the camera through the system's camera
permission, a camera mark shows beside it. An app that opens the camera
directly, without asking, is not seen; most browsers ask.

The Microphone disc in Quick settings mutes the microphone and says "Muted",
"In use" or "On".

## When you share your screen

While a call or a stream shows your screen, Takumi keeps what is yours out
of it:

- messages from your apps wait until you stop sharing, so nobody reads them
  over your shoulder; urgent ones still show;
- a QR code on a card (sharing your Wi-Fi, remote help) stays hidden until
  you press Enter;
- password managers (KeePassXC, Secrets, Bitwarden, 1Password) show as a
  black rectangle to the people watching, and normally to you;
- an amber **Sharing** mark in the capsule says it is on; a click on it stops
  it or changes what is shared.

More in [Screenshots and recording](capture.md).

## What Takumi sends over the internet

Nothing phones home. What does use the network:

- **Updates**: once a day it asks the package servers what is new, never on a
  metered network.
- **The assistant**: it talks to the service you chose, and only when you ask
  it something. See [The assistant](the-assistant.md).
- **Dictation** is written down on this computer; the sound never leaves it.
- **Location and weather** are off until you turn them on. "Find it online" in
  setup asks ipinfo.io once, only when you press it.
- **Backups** to a cloud are encrypted on this computer before they leave.
- **Wi-Fi** checks whether a network wants a sign-in page, as hotels and
  cafés do.
