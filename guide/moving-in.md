# Move in from your old computer

<!-- words: migrate transfer copy import bookmarks onedrive icloud migration assistant new computer -->

Bring your files from a Mac or a Windows PC, then your bookmarks, passwords, Wi-Fi networks and apps. Nothing changes
on the old computer unless you delete the passwords file at the end. Nothing here is replaced.

## Before you begin

Decide how the two computers will meet:

- **On this network**: both are on at home, on the same network. Nothing is installed on the old one.
- **On a USB drive or disk**: you copied your files to a drive, or took the old disk out. Choose this for Windows
  beside Takumi too.
- **In a cloud folder**: your files are in OneDrive, Google Drive or Dropbox, and it is [set up
  here](drives-and-cloud.md).

Takumi cannot read a Mac's own disk. Use the network, or copy the files to a USB drive on the Mac.

## Share your folder from a Windows PC

Do this on the PC when you use the network:

1. In File Explorer, go to `C:\Users`.
2. Right-click your folder and choose **Properties**.
3. On the **Sharing** tab, choose **Share…**, then **Share**.
4. If Windows asks, turn on file sharing for private networks.
5. In **Settings › System › About**, note the device name.

## Share your folder from a Mac

Do this on the Mac when you use the network:

1. In **System Settings › General › Sharing**, turn on **File Sharing**.
2. Press ⓘ beside it, then **Options…**.
3. Under **Windows File Sharing**, turn on your account.

If iCloud Photos keeps your pictures in iCloud, download them to the Mac first.

## Copy your files

Now go to the new computer:

1. Press `Super+Space`, type `move in` and press Enter.

   <!-- try: move in | Open Move in -->
2. Choose where the old computer is, and press **Continue**.
3. On a network, type the PC's name or choose the Mac, then type your user name and password there. For a Microsoft
   account, use its email and password, not the PIN.
4. Choose the folders to bring. Move in shows their size and the space you have.
5. Press **Bring**. You can keep working while it copies.
6. When it finishes, press **Open Files**.

If the old computer goes to sleep or a drive comes loose, wake it or plug it in, then press **Carry on**. Move in also
offers this the next time you open it.

When a file with the same name is already here, yours stays. The old one gets `(from old computer)` in its name.

## Bring bookmarks and passwords

Firefox imports both. Move in reads the bookmarks of Chrome, Edge and Brave by itself, but passwords must be exported:

1. On the old computer, export the passwords from the browser to the Desktop. Move in shows how for each browser.
2. In Move in, on **What to bring**, choose **Bookmarks and passwords**.
3. Press **Look again**, then **Open Firefox**.
4. Follow the two steps Move in shows.
5. Come back and press **Delete the passwords file**.

> [!WARNING]
> The exported file holds every password in plain text. If you saved a copy elsewhere, delete it too and empty the
> Trash.

If you used Firefox, sign in to your Mozilla account on both computers instead.

## Bring Wi-Fi networks

The old computer has to save its networks first:

1. In Move in, on **What to bring**, choose **Wi-Fi networks**.
2. Copy the line it shows for Windows or for a Mac.
3. On the old computer, paste it into Terminal and press Enter. On Windows, open **Terminal (Admin)**.
4. In Move in, press **Look again**, then add the networks.

This computer joins each network when you are near it. A network that came without its password asks for it then.

## Find your apps again

On **What to bring**, choose **Apps**. Move in lists each app you used beside one that does the same here, such as
GIMP for Photoshop. **Get** installs it. If the list is empty, Move in shows a line to run on the old computer.

Some apps have no match. To run a Windows program itself, see
[Run Windows apps and games](windows-apps-and-games.md).

## Learn more

- [Where things are now](coming-from.md): the Takumi name for what you knew.
- [Files](files-and-drives.md): find, move and restore what you brought.
- [Back up your files](backups.md): keep hourly copies from the first day.
