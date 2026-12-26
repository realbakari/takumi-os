# Install Takumi

<!-- words: iso usb stick setup disc rufus etcher secure boot dual boot reset sell recovery code -->

Put Takumi on a PC from a USB stick. The setup asks five questions, gives you a recovery code, and then opens your
desktop. Allow about an hour, most of it waiting.

> [!WARNING]
> Setup can erase the whole disk. Copy everything you want to keep to another drive first.

## Before you begin

You need these things:

- a PC from the last ten years or so (it must start with UEFI), with a disk of 30 GB or more
- a USB stick of 8 GB or more, which will be erased
- a computer to make the stick on; the same PC works
- the charger, if the PC is a laptop

The install itself needs no internet.

To keep Windows, first make room for Takumi beside it:

1. In Windows, open Disk Management.
2. Right-click the C: drive and choose **Shrink Volume**.
3. Free 40 GB or more.
4. If the disk is locked with BitLocker, save its recovery key. Windows asks for it once after the install.

## Download Takumi

The download is 4 to 5 GB, so it may come in several parts:

1. Open [Takumi's releases](https://github.com/realbakari/takumi-os/releases) and choose the newest **setup disc
   (x86_64)**.
2. Under **Assets**, download every file whose name starts with `takumi-` into your Downloads folder.
3. If the files end in `.part0`, `.part1` and so on, join them and check the result with the lines below.

On a Mac or Linux, open Terminal and run these lines:

```
cd ~/Downloads
cat takumi-*-x86_64.iso.part* > takumi-x86_64.iso
shasum -a 256 takumi-x86_64.iso
```

On Windows, open Downloads in File Explorer, type `cmd` in the address bar and press Enter. Run these lines, with the
version in your files' names and every part you have, in order:

```
copy /b takumi-0.1.0-x86_64.iso.part0 + takumi-0.1.0-x86_64.iso.part1 + takumi-0.1.0-x86_64.iso.part2 takumi-x86_64.iso
certutil -hashfile takumi-x86_64.iso SHA256
```

The last line prints a long number. Open the `.sha256` file you downloaded in a text editor. If its number is
different, download the parts again.

## Make the USB stick

Use [balenaEtcher](https://etcher.balena.io) on a Mac, or
[Rufus](https://rufus.ie) on Windows.

With balenaEtcher:

1. Choose **Flash from file** and pick the `.iso` file.
2. Choose **Select target** and pick the stick. Check its size.
3. Choose **Flash!** and wait until it finishes.
4. If the Mac says it cannot read the disk, choose **Ignore**.

With Rufus:

1. Under Device, choose the stick.
2. Press SELECT and pick the `.iso` file.
3. Press START. When Rufus asks how to write it, choose **DD image mode**.

## Start the PC from the stick

Takumi's stick starts only when Secure Boot is off:

1. Turn the PC on and tap its setup key at once: often `F2`, `Delete`, `F10` or `Esc`.
2. Find Secure Boot, set it to Disabled, then save and exit.
3. Turn the PC off and plug in the stick.
4. Turn it on and tap its boot-menu key at once: often `F12`, `F9` or `Esc`.
5. Choose the USB stick. The setup screen opens.

If it does not, see [Fix a problem](when-something-is-wrong.md).

## Try it before you install

On the first page, **Look around first** opens the desktop from the stick. It needs 4 GB of memory. Nothing on the PC
changes, and nothing you make there is kept. To go back to setup, press **Install** in the bar at the bottom of the
screen.

## Answer the five questions

Press Enter to go on, and `Esc` to go back:

1. Choose your language. Type a language or a country to find it.
2. Choose your keyboard, and try it in the field below the list.
3. Type your city, or one near it, to set the clock.
4. Choose **For me**, then type your name and a password, twice. The password also locks the disk.
5. Choose the disk. To keep Windows, choose **Beside Windows**.
6. Press **Erase and install** or **Install beside Windows**, then press it again when it asks.

## Keep your recovery code

The recovery code opens the disk if you forget your password. Setup shows it at the end:

1. Write down the 36 digits, or photograph them. Keep them away from the computer.
2. Type the last six digits to go on.
3. Take out the stick and press **Restart**.
4. Type your password when the computer asks. Your desktop opens.

To replace the code later, type `recovery code` in the Palette, the search that opens with `Super+Space`. Choose
**New recovery code**. The old one stops working.

<!-- try: recovery code | Open recovery code -->

## Set it up for someone else

You can install Takumi and let its owner choose their own name and password:

1. At the fourth question, choose **For someone else**.
2. Type a password for now, twice.
3. When setup finishes, take out the stick and press **Turn off**.
4. Give the owner the computer and that password.

At the first start, the owner types your password once. They then choose their own, which replaces it, and get a
recovery code only they have seen.

## Erase a computer to start again

Do this before you sell a computer or give it away:

1. Open the Palette, type `erase` and choose **Erase this computer**.

   <!-- try: erase this computer | Open Erase this computer -->
2. Say yes, then type the word `erase`.
3. Type your password, then a password for the next start, twice. The computer restarts and erases.

This removes every account and its files, saved Wi-Fi networks, Bluetooth pairings, fingerprints and older systems.
Apps and printers stay.

> [!WARNING]
> Erased files cannot be brought back in Takumi, but special tools might still find pieces. To rule that out, install
> again from the USB stick.

## Learn more

- [Your first hour](your-first-hour.md): get online, open an app and move between windows.
- [Move in from your old computer](moving-in.md): bring your files, passwords and Wi-Fi networks.
- [Passwords, locking and privacy](privacy-and-security.md): change your password, or unlock with a finger.
