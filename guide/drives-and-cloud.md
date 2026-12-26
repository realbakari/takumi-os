# Drives and cloud storage

Use USB sticks and memory cards, see OneDrive, Google Drive or Dropbox as a folder, and get space back when the disk is
full.

<!-- words: usb stick sd card external disk eject format erase iso flash image onedrive google drive dropbox icloud
full storage -->

## Open a drive

Plug the drive in. It opens by itself, and the Core, the bar at the bottom of the screen, says its name and how much
room is left. Press the message to see the drive in Files.

To open it later, type `usb` in the Palette, the search that opens with `Super+Space`. `Super` is the Windows key, or
Command on a Mac keyboard.
<!-- try: usb | See your drives -->

If the drive does not open, the message says why:

| The message says | What to do |
|---|---|
| **is locked** | Choose the drive in the Palette, then type its password |
| **formatted for a Mac (APFS)** | Copy the files on a Mac to a drive formatted as exFAT |
| **has nothing Takumi can read** | Erase the drive to use it, as below |
| **is failing** | Copy what you need now, and stop using the drive |

## Take a drive out

Eject a drive before you unplug it, so that nothing is lost:

1. In the Palette, type `eject` and choose the drive.
   <!-- try: eject | Eject a drive -->
2. Wait until the Core says that you can take it out.

If an app still uses a file on the drive, the Core says so. Close the file, then eject again.

## Use a cloud folder

OneDrive, Google Drive and Dropbox can each be a folder in your home folder and at the side of Files:

1. In the Palette, type `cloud` and choose **Add OneDrive**, **Add Google Drive** or **Add Dropbox**.
   <!-- try: cloud | Add a cloud folder -->
2. If Takumi asks to install something first, press Enter and type your password.
3. Sign in on the page that opens in your browser, and allow access. The folder appears in Files.

A file downloads when you open it, and your changes are sent back. You need the internet to use the folder, and you
cannot yet keep chosen files on the computer in advance. iCloud Drive is not available.

To stop using a cloud, type `disconnect` and its name. Your files stay in the cloud. If you also choose to sign out,
changes that were not sent yet are lost.

## Erase a drive

Erasing removes everything on a USB drive or memory card and makes it ready to use again. The disk inside the computer
is never offered.

> [!WARNING]
> Erasing cannot be undone. Copy what you want to keep first.

1. In the Palette, type `format`. Each drive has three rows, described in the table below.
   <!-- try: format | Erase a drive -->
2. Choose the row for what you will use the drive with, and press Enter.
3. Read what will be erased, then press `Shift+Enter`.
4. Press Enter again within five seconds.

The end of each row says what the drive will work with:

| The row ends with | Choose it for |
|---|---|
| **for Mac, Windows and Linux** | almost everything |
| **for cameras and TVs** | older devices; no file can be over 4 GB |
| **for Linux only** | a drive that stays with Linux computers |

To rename a drive, check it for errors or split it into parts, open the **Disks** app.

## Write a disk image to a USB stick

A disk image is a file ending in `.iso` or `.img`, such as an installer or a system for a Raspberry Pi:

1. Plug in the USB stick or memory card. Everything on it will be erased.
2. In Files, right-click the image and choose **Write to a USB stick**.
3. Type the drive's name when the Core asks for it, then your password.
4. Wait until the Core says that you can take it out.

## Free up space

Takumi can remove old downloads, older versions of the system and old logs. Your files are not touched:

1. In the Palette, type `free up space` and choose **Free up space**.
   <!-- try: free up space | Free up space -->
2. Press Enter, then type your password.
3. Choose whether to empty the Trash too. What is in it cannot be brought back.

To see which folders are the biggest, type `what fills my disk` and press Enter.
<!-- try: what fills my disk | See what fills the disk -->

## Check a disk's health

In the Palette, type `drive health` and choose **Check drive health**. It asks for your password, then says whether each
disk inside the computer is healthy, wearing out or failing. If one is failing, copy your files off it now. Most USB
drives do not report their health.
<!-- try: drive health | Check drive health -->

## Learn more

- [Files](files-and-drives.md): find, move and send what is on a drive.
- [Back up your files](backups.md): keep copies on a drive or in the cloud.
- [Fix a problem](when-something-is-wrong.md): what to do when the disk is full or a drive does not appear.
