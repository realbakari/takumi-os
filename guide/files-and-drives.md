# Files and drives

This page covers Files, signing a PDF, USB sticks and memory cards, erasing a
drive, writing a disk image to a stick, OneDrive, Google Drive and Dropbox as
folders, and freeing up space. Drives open by themselves when you plug them
in; everything else is a row in the Palette.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Open your files | Finder | File Explorer | `Super+E` |
| Sign a PDF | Markup in Preview | Fill & Sign in a PDF app | "Sign a PDF" in the Palette |
| Take out a USB stick | Eject in Finder | Safely Remove Hardware | "Eject" and the drive's name in the Palette |
| Erase a stick | Disk Utility | Format in File Explorer | `format` in the Palette |
| See what fills the disk | Storage in System Settings | Storage | "What fills my disk" |

## Open Files

`Super+E` opens Files on your home folder. Down the side are your folders,
the ones you keep there (Ctrl+D), your drives with how full each is, the Trash
and how much room this computer has left.

- **Walk with the arrows**, Enter opens, Backspace goes up. Type a few letters
  to jump to a name. Ctrl+L lets you type a path.
- **Space** shows the file under the keys at the right: a picture, a PDF's
  first page, a video's frame, a text's first lines. The arrows walk on.
- **What a file really is** is read from its contents, not its name. A web page
  saved as `report.pdf` says so in the preview, with Rename beside it, and a
  Windows program calling itself `invoice.pdf` is not opened by Enter.
- **Ctrl+1 and Ctrl+2** switch between the grid and the list. In the list
  each file's size sits on one scale, so the big ones stand out.
- **The line at the foot** shows when everything changed, from now back
  years.
- **Right-click** (or the Menu key) for everything else: Open with, Rename,
  Copy, Take out here for a zip, Put in a zip, Send to…, Move to the Trash.
- **Code** wears its language's coloured dot, and a folder of code shows its
  languages by share, as GitHub does.
- **Ctrl+Z** takes back what you just did: a trashing, a rename, a move.

Delete puts things in the Trash, from where they can be put back. Emptying
the Trash is the one thing that cannot be undone, so you hold the button
until it fills. To have another app open folders, type `default` in the
Palette and press Enter on "Files: Files".

## Get back an earlier version

Select one file in your home folder and press **Ctrl+E**, or choose **Earlier
versions** from its menu. Press **Left** for an older version and **Right**
for a newer one. The dates come from changes recorded in your backup index.
A backup in which the file stayed the same may have no separate entry.

Press **Enter** or choose **Restore a copy** to save that version beside
the current file. Your original stays in place. **Ctrl+Z** moves the copy
to the Trash. To leave without restoring, press **Esc**.

## Sign a PDF

Type "Sign a PDF" in the Palette, or "sign" and part of the PDF's name
("sign lease"). It offers the PDF you copied in Files, or the newest one in
Downloads, or lets you choose.

The first time, it asks you to make your signature:

- Press Enter to draw it with the mouse, the touchpad or a pen, above the
  line on the white sheet, then press **Use this signature**. **Clear** starts
  again.
- Or press Esc, and type your name: it is set in italics, the way a typed
  signature looks.

Takumi keeps your signature for next time, when it asks "Use your saved
signature?". Say no to make a new one in its place.

Then it asks "Put it at the bottom right of the last page?". Enter puts it
there. Say no to choose the page and the corner.

The signed copy is saved beside the PDF, with "(signed)" in its name, and
opens so you can look at it. The PDF itself is never changed. A PDF locked
with a password cannot be signed: Takumi says so.

## Plug in a USB stick or a memory card

A drive opens by itself when you plug it in. The Core says which one came and
how much room is left, such as **SanDisk 64 GB · 41 GB free · press to
open**. A press opens it in Files. The name is the brand and the size printed
on it. A card in a reader with no brand of its own is "SD card 32 GB".

Later, type `usb`, `drive` or the drive's name in the Palette. Its row says
how full it is, and Enter opens it.

- **A locked drive** (encrypted) says **SanDisk 64 GB is locked**. Enter on
  its row asks for its password in the Core.
- **A drive Takumi cannot read** says why, for example "it is formatted for a
  Mac (APFS), which Takumi cannot read".
- **A blank drive** says it has nothing Takumi can read, and offers to erase
  it for use.
- **A drive that is failing** says so once: **SanDisk 64 GB is failing**. It
  gives errors when it is read or written. Copy what you need off it and stop
  using it. If it is only the folders on it that are damaged, the Core says
  that instead, and `takumi doctor` can tell you more.

## Take a drive out

Type `eject` in the Palette and press Enter on "Eject SanDisk 64 GB", or eject
it in Files. Whatever was still being written is written first, then the
drive powers off and the Core says "You can take out SanDisk". If an app
still has a file open from it, nothing is powered off and the Core says so:
close that file, then eject again.

A drive taken out while it was still open gets a word: eject it first next
time, so nothing is lost.

## Erase a drive

Type `format` in the Palette. Each drive has three rows:

| Row | Becomes | For |
|---|---|---|
| Format SanDisk 64 GB for Mac, Windows and Linux | exFAT | files of any size, read everywhere |
| Format SanDisk 64 GB for cameras and TVs | FAT32 | older devices; no file over 4 GB |
| Format SanDisk 64 GB for Linux only | ext4 | Linux owners and permissions; the drive is yours |

Enter on the row starts it, and the Core names the drive and what is on it:
"Erase SanDisk 64 GB? Everything on it goes: DCIM, Notes.txt and Taxes
2025.pdf." Erasing is a big change, so that question has no default answer:
Enter alone does nothing, `Shift+Enter` goes ahead, and Esc keeps the drive
as it is. Then press Enter within five seconds on "Press Enter again to
erase SanDisk 64 GB". Only USB drives and memory cards are
offered, never the disk inside the computer.

From a terminal: `takumi drive format SanDisk exfat`.

## Write a disk image to a USB stick

To put an installer or a Raspberry Pi system on a stick or a memory card,
type `iso` or `image` and choose "Write a disk image to a USB stick". It
takes a `.img` or `.iso` file, also compressed as `.img.xz`, `.img.zst` or
`.img.gz`. It uses the image you copied in Files, or one you pick in Files
with right-click › Write to a USB stick; otherwise it asks about
the newest one in Downloads.

The stick is erased, so the Core wants its name typed, not Enter alone:
"Everything on Kingston 16 GB is erased and raspios.img.xz is written there.
Type Kingston to go on". It asks for your password once and shows how far it
has got. At the end it says "You can take it out". An image bigger than the
drive is refused before anything is erased.

## OneDrive, Google Drive and Dropbox as folders

Type the cloud's name and choose "Add OneDrive", "Add Google Drive" or "Add
Dropbox". The first time, the Core offers to install what it needs, then
opens the cloud's sign-in page in your browser. Then the cloud is a folder in
your home, such as `~/OneDrive`, with a place in Files' sidebar, from every
login on.

Files come down when you open them and are kept on this computer, up to 10 GB
for each cloud. What you change or add is sent back. It needs the internet:
offline, the folder may not list. Files cannot yet be kept on this computer
before you open them, and iCloud Drive is not offered.

"Disconnect OneDrive" removes the folder, then asks whether to sign out and
free what is kept on this computer too. Changes not sent yet are lost if you
sign out.

## Check a drive's health

Type `drive health` and choose "Check drive health". Each disk inside the
computer says how it is, in words: **Samsung SSD 980 1TB · Healthy · 2% worn ·
1,200 hours**. A disk that is wearing out says "replace it soon", one that is
failing "copy what matters off it now". It asks for your password. Most USB
drives do not report their health.

## Free up space

Type `free up space` in the Palette and choose "Free up space". Takumi says
what can go, asks once and asks for your password once: old downloaded
packages, older systems beyond the newest three good ones, packages nothing
uses, and old logs. Then it asks a second time about the Trash, since what is
in it cannot be brought back. It ends with how much came back, such as "4.2
GB freed".

"What fills my disk" says how much is free and opens Disk Usage, a map of
what takes the space.

"Check this computer" (type `something is wrong`) also looks at the space:
under 5 GB free, it removes old downloaded packages by itself, after asking
for your password. See [When something is wrong](when-something-is-wrong.md).

## The Trash

Deleting a file in Files moves it to the Trash, in Files' sidebar, where you
can bring it back. "Free up space" offers to empty it. Backups leave the Trash
out ([Updates and going back](updates-and-going-back.md)).

## Not there yet

- Naming a drive, checking it for errors, and partitions.
- CDs and DVDs.
- Reading a drive formatted for a Mac (APFS).
