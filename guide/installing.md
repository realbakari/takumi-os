# Installing Takumi

You need a PC that starts with UEFI (almost any PC from the last ten years), a
USB stick of **8 GB or more**, and about an hour, most of it waiting. Takumi
either takes a whole disk, erasing it, or goes beside Windows into free space
you make for it. Copy anything you want to keep off the computer first.

You make the stick on any computer: a Mac, a Windows PC, or the PC you are
installing on before you erase it. Nothing is installed on that computer;
it only writes the stick.

## 1. Download the disc

Open [Takumi's releases](https://github.com/realbakari/takumi-os/releases)
and choose the newest **setup disc (x86_64)**. Under **Assets**, download
every file whose name starts with `takumi-<version>-x86_64.iso` into one
folder (your Downloads folder is fine). That is either:

- one `.iso` file and its `.sha256` file, or
- the disc in parts (`.iso.part0`, `.iso.part1`, …) and its `.sha256`
  file. GitHub keeps each file under 2 GB, so a bigger disc comes in pieces
  you put back together in the next step.

The disc carries every package Takumi installs, so installing needs no
network, and the download is large: 4 to 5 GB.

## 2. Put the parts together and check the disc

This is the one step that needs a few typed lines. Skip the joining if you
downloaded one `.iso`; do the check either way: it catches a download that
came down incomplete.

**On a Mac.** Open Terminal (press ⌘ Space, type Terminal, press Enter) and
type each line, then Enter:

```
cd ~/Downloads
cat takumi-*-x86_64.iso.part* > takumi-x86_64.iso
shasum -a 256 takumi-x86_64.iso
```

The first line goes to Downloads, the second joins the parts (it takes a
minute and prints nothing), the third prints a long number. Open the
`.sha256` file in TextEdit: its number must be the same. If it is not,
download the parts again.

**On Windows.** Open the Downloads folder in File Explorer, type `cmd` in
its address bar and press Enter. A black window opens in that folder. Type,
naming every part you have, in order:

```
copy /b takumi-0.1.0-x86_64.iso.part0 + takumi-0.1.0-x86_64.iso.part1 + takumi-0.1.0-x86_64.iso.part2 takumi-x86_64.iso
certutil -hashfile takumi-x86_64.iso SHA256
```

Use the version in your files' names. The second line prints a long number;
open the `.sha256` file in Notepad: its number must be the same.

**On Linux.** `cat takumi-*-x86_64.iso.part* > takumi-x86_64.iso`, then
`sha256sum takumi-x86_64.iso`, and compare.

## 3. Write it to the USB stick

The stick is erased.

**On a Mac**, with [balenaEtcher](https://etcher.balena.io), which only
offers removable drives, so it cannot erase the Mac's own disk:

1. Download balenaEtcher for macOS, open it and drag it into Applications.
2. Plug in the stick and open balenaEtcher. If macOS says it came from the
   internet, choose Open.
3. **Flash from file**: choose the `.iso`. **Select target**: choose the
   stick (check its size). **Flash!**, and type your Mac's password.
4. When it says Flash Complete, macOS may say the disk is not readable:
   choose **Ignore**. The stick is now made for a PC, not for a Mac. Eject
   it.

**On Windows**, with [Rufus](https://rufus.ie): choose the stick under
Device, press SELECT and choose the `.iso`, press START, and when Rufus
asks how to write it, choose **DD image mode**. balenaEtcher works on
Windows too.

## 4. Get the computer ready

Turn off **Secure Boot**: Takumi's disc is not signed for it yet. With the
computer off, press the power button and at once tap its setup key again and
again: F2 on most laptops, Del on most desktops, F10 on HP, Esc on some.
A settings screen opens; the mouse may not work there, so use the arrow keys
and Enter. Find **Secure Boot** under the Boot or Security tab, set it to
Disabled, then Save and Exit (often F10).

Keep a laptop on its charger for the install.

## 5. Start from it

Plug in the stick. Turn the computer on and at once tap its boot-menu key: F12 on most Dell and Lenovo
laptops, F9 on HP, Esc or F2 on many others. Choose the USB stick (it may
say UEFI and the stick's brand) with the arrow keys and Enter. The 匠 tile
appears on a dark screen, then setup. A screen that stays black, or an
error, is worth a photo for whoever helps you: [when something is
wrong](when-something-is-wrong.md).

Nothing needs a network. Every package Takumi installs is on the stick.

## Look around first

On a disc that carries it, the first question offers **Look around first**: it opens Takumi itself, running
from the stick, before anything is installed. It is the whole desktop: join
Wi-Fi, play some music, try the themes, open the Palette with `Super+Space`.
It runs in the computer's memory, so nothing on the computer changes, and
nothing you make there is kept after it turns off. It needs a computer with
4 GB of memory or more.

When you are ready, type "install" in the Palette and choose **Install
Takumi**, or press the small **Install** mark in the Core. Your open apps
close and setup comes back where you left it.

A few things wait until Takumi is installed, and say so when you ask:
updates, going back to an earlier system, backups, firmware updates,
hibernating, and the screen lock (there is no password yet).

## Five questions

1. **Which language?** The language your apps and desktop will speak. Setup
   guesses from the computer's own language; type a language or a country to
   find yours. Setup changes to it as you pick it, in the eight languages
   Takumi speaks; in others it stays in English and says so.
2. **Which keyboard is this?** It starts on the keyboard most people who
   speak your language use. Type a language or a country to find yours, press
   Enter to pick it, and try it in the field under the list. Enter again goes
   on.
3. **Where are you?** Type your city, or one near it in the same time zone.
   The clock and the sky follow. With a network cable in, "Find it online"
   asks ipinfo.io where you are, once, and only when you press it.
4. **Who is this computer for?** Your name and a password, twice. You type
   this password when the computer starts; it also locks the disk. Choose
   "For someone else" to set it up for a person who is not here: see below.
5. **Where should Takumi go?** Pick the disk. Setup says what is on it now;
   "Erase and install" turns red and needs a second press. To keep Windows,
   first give Takumi room in Windows: open Disk Management, right-click the
   C: drive, choose Shrink Volume and free 40 GB or more. Setup then offers
   "Beside Windows", and a menu at every start lets you choose.

## Your recovery code

At the end, setup shows a recovery code: 36 digits in six groups, and a code
your phone's camera can keep. If you ever forget your password, the code
opens the disk instead. Write it down or photograph it, and keep it away from
the computer. Setup asks for its last six digits before going on.

To make a new code later, open the Palette (`Super+Space`), type "recovery
code" and choose "New recovery code". The old code stops working.

## The first start

Take the stick out and restart. The computer asks for your password once,
under the 匠 tile, then opens your desktop. [Your first hour](your-first-hour.md)
takes it from there.

## Setting it up for someone else

On "Who is this computer for?", choose **For someone else** and type a
password for now, twice. Takumi installs with no account and no recovery code
yet. Turn the computer off and give it to its owner with that password.

When it first starts, it asks for that password once. Then its owner sees the
same setup screen: their language, their keyboard, their city, and their own
name and password. That password replaces yours on the disk, and they get
their own recovery code, which nobody else has seen. Then their desktop opens.

## Erasing a computer to start again

To sell or give away a computer, or to start over: `Super+Space`, type
`erase` and choose **Erase this computer**. Takumi asks you to type the word
erase, your password, and a password for the next start. Then it restarts,
and before anyone logs in it removes every account and its files, saved
Wi-Fi networks, Bluetooth pairings, fingerprints, older systems kept for
undoing updates, and the logs. The computer then asks who it is for, as
above, and its new owner chooses their own password and gets a new recovery
code. The old password, recovery code and security chip no longer open the
disk.

What it does not do: the apps and Takumi itself stay, and so do printers.
Deleted files are removed, not overwritten, and the disk keeps its own key,
so someone with special tools and the old way into the disk could in
principle find pieces of them. To be sure nothing can be recovered, install
Takumi again from the USB stick instead: that gives the disk a new key.
